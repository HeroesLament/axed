defmodule Axed.Path.Table do
  @moduledoc """
  The path table — what destinations we know how to reach.

  Public API is `lookup/1`, `update/2`, `delete/1`, `list/0`. Implementation
  is ETS for fast reads, with DETS persistence so a restart doesn't lose
  what we've learned (the telco-correct default — a switch shouldn't have
  to relearn the network every boot).

  Writes go through this GenServer for serialization with DETS persistence.
  Reads hit ETS directly via `lookup/1` — no GenServer call on the hot path.

  ## Path record

      %Axed.Path{
        destination: <<...>>,         # 16-byte hash
        next_hop: <<...>>,            # 16-byte hash of next hop
        interface: "eth-udp-0",       # name of the interface
        hops: 2,
        expires_at: ~U[...],
        learned_at: ~U[...]
      }

  ## Cluster seam

  All call sites use this module's API rather than touching ETS directly.
  When virtual chassis lands, writes here will additionally replicate via
  `AxedCore.Cluster`; reads stay local. Call sites don't change.
  """

  use GenServer
  require Logger

  alias AxedCore.EventBus

  @ets __MODULE__
  @name __MODULE__

  # ==========================================================================
  # Public API
  # ==========================================================================

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: @name)
  end

  @doc "Look up a path for a destination hash. Returns nil if unknown."
  @spec lookup(binary()) :: Axed.Path.t() | nil
  def lookup(destination) when is_binary(destination) do
    case :ets.lookup(@ets, destination) do
      [{^destination, path}] -> path
      [] -> nil
    end
  end

  @doc "Insert or update a path."
  @spec update(binary(), Axed.Path.t()) :: :ok
  def update(destination, %Axed.Path{} = path) when is_binary(destination) do
    GenServer.call(@name, {:update, destination, path})
  end

  @doc "Remove a path."
  @spec delete(binary()) :: :ok
  def delete(destination) when is_binary(destination) do
    GenServer.call(@name, {:delete, destination})
  end

  @doc "List all known paths."
  @spec list() :: [Axed.Path.t()]
  def list do
    :ets.tab2list(@ets) |> Enum.map(fn {_dest, path} -> path end)
  end

  @doc "Count of entries in the path table."
  @spec count() :: non_neg_integer()
  def count, do: :ets.info(@ets, :size)

  @doc """
  Remove every path that uses the given interface.

  Called by interface processes when they go down — those paths are stale.
  """
  @spec drop_interface(String.t()) :: non_neg_integer()
  def drop_interface(iface_name) when is_binary(iface_name) do
    GenServer.call(@name, {:drop_interface, iface_name})
  end

  # ==========================================================================
  # GenServer
  # ==========================================================================

  @impl true
  def init(_opts) do
    :ets.new(@ets, [:set, :protected, :named_table, read_concurrency: true])

    dets_path = dets_path()
    File.mkdir_p!(Path.dirname(dets_path))

    {:ok, _} = :dets.open_file(@ets, file: String.to_charlist(dets_path), type: :set)

    # Populate ETS from DETS on boot.
    :dets.to_ets(@ets, @ets)

    Logger.info("path table loaded: #{count()} entries from #{dets_path}")
    {:ok, %{dets_path: dets_path}}
  end

  @impl true
  def handle_call({:update, dest, path}, _from, state) do
    :ets.insert(@ets, {dest, path})
    :dets.insert(@ets, {dest, path})

    EventBus.emit(:info, :path, "learned #{short(dest)} via #{path.interface}",
      destination: dest,
      interface: path.interface,
      hops: path.hops
    )

    {:reply, :ok, state}
  end

  def handle_call({:delete, dest}, _from, state) do
    :ets.delete(@ets, dest)
    :dets.delete(@ets, dest)

    EventBus.emit(:info, :path, "removed #{short(dest)}", destination: dest)
    {:reply, :ok, state}
  end

  def handle_call({:drop_interface, iface}, _from, state) do
    matches =
      :ets.tab2list(@ets)
      |> Enum.filter(fn {_dest, path} -> path.interface == iface end)

    Enum.each(matches, fn {dest, _path} ->
      :ets.delete(@ets, dest)
      :dets.delete(@ets, dest)
    end)

    count = length(matches)

    if count > 0 do
      EventBus.emit(:info, :path, "removed #{count} paths (iface #{iface} down)",
        interface: iface,
        count: count
      )
    end

    {:reply, count, state}
  end

  @impl true
  def terminate(_reason, _state) do
    :dets.close(@ets)
  end

  # ==========================================================================
  # Internals
  # ==========================================================================

  defp dets_path do
    Path.join([AxedCore.Config.data_dir(), "control", "path_table.dets"])
  end

  defp short(<<a, b, c, d, _::binary>>), do: Base.encode16(<<a, b, c, d>>, case: :lower) <> "…"
  defp short(other), do: inspect(other)
end
