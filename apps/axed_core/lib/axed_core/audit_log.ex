defmodule AxedCore.AuditLog do
  @moduledoc """
  Persistent audit log.

  Subscribes to the EventBus for `:audit` severity and `:operator` category
  events. Writes them to a daily-rotated file in the data directory.

  This is the substrate for `axectl events`, Patchbay's audit pane, and
  forensic operator inspection.

  0.1.0 implementation: append-only text file, one event per line, JSON
  encoded. A real telco switch would use a binary tamper-evident format
  with periodic signing; we'll get there.
  """

  use GenServer
  require Logger

  @name __MODULE__

  defstruct [:io_device, :current_path]

  # ==========================================================================
  # Client API
  # ==========================================================================

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: @name)
  end

  @doc """
  Read recent audit entries. For 0.1.0 this reads the current day's file.
  """
  @spec tail(non_neg_integer()) :: [AxedCore.Event.t()]
  def tail(n \\ 100) do
    GenServer.call(@name, {:tail, n})
  end

  # ==========================================================================
  # GenServer
  # ==========================================================================

  @impl true
  def init(_opts) do
    AxedCore.EventBus.subscribe(:all)
    state = open_today()
    {:ok, state}
  end

  @impl true
  def handle_info({:axed_event, event}, state) do
    if should_persist?(event) do
      state = write_event(state, event)
      {:noreply, state}
    else
      {:noreply, state}
    end
  end

  def handle_info(_msg, state), do: {:noreply, state}

  @impl true
  def handle_call({:tail, n}, _from, state) do
    entries = read_tail(state.current_path, n)
    {:reply, entries, state}
  end

  @impl true
  def terminate(_reason, %{io_device: io}) when not is_nil(io) do
    File.close(io)
  end

  def terminate(_reason, _state), do: :ok

  # ==========================================================================
  # Internals
  # ==========================================================================

  defp should_persist?(%{severity: :audit}), do: true
  defp should_persist?(%{category: :operator}), do: true
  defp should_persist?(%{severity: :error}), do: true
  defp should_persist?(%{severity: :warn}), do: true
  defp should_persist?(_), do: false

  defp open_today do
    dir = Path.join(AxedCore.Config.data_dir(), "audit")
    File.mkdir_p!(dir)

    today = Date.utc_today() |> Date.to_iso8601()
    path = Path.join(dir, "audit-#{today}.log")
    {:ok, io} = File.open(path, [:append, :utf8])

    %__MODULE__{io_device: io, current_path: path}
  end

  defp write_event(state, event) do
    state = maybe_rotate(state)
    line = encode_event(event)
    IO.write(state.io_device, line <> "\n")
    state
  end

  defp maybe_rotate(state) do
    today = Date.utc_today() |> Date.to_iso8601()

    if String.contains?(state.current_path, today) do
      state
    else
      File.close(state.io_device)
      open_today()
    end
  end

  defp encode_event(event) do
    # Simple stable encoding — no JSON dep yet.
    # Format: TS|SEV|CAT|MESSAGE|META
    [
      DateTime.to_iso8601(event.ts),
      Atom.to_string(event.severity),
      Atom.to_string(event.category),
      escape(event.message),
      escape(inspect(event.meta))
    ]
    |> Enum.join("|")
  end

  defp escape(s) when is_binary(s) do
    s
    |> String.replace("\\", "\\\\")
    |> String.replace("|", "\\|")
    |> String.replace("\n", "\\n")
  end

  defp read_tail(path, n) do
    case File.read(path) do
      {:ok, content} ->
        content
        |> String.split("\n", trim: true)
        |> Enum.take(-n)
        |> Enum.map(&decode_event/1)
        |> Enum.reject(&is_nil/1)

      {:error, _} ->
        []
    end
  end

  defp decode_event(line) do
    case String.split(line, "|") do
      [ts, sev, cat, msg, _meta] ->
        with {:ok, dt, _} <- DateTime.from_iso8601(ts) do
          %AxedCore.Event{
            ts: dt,
            severity: String.to_atom(sev),
            category: String.to_atom(cat),
            message: unescape(msg)
          }
        else
          _ -> nil
        end

      _ ->
        nil
    end
  end

  defp unescape(s) do
    s
    |> String.replace("\\n", "\n")
    |> String.replace("\\|", "|")
    |> String.replace("\\\\", "\\")
  end
end
