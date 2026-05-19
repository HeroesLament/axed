defmodule AxedCore.Members do
  @moduledoc """
  Cluster membership — single-node stub.

  Returns just this node today. Same API seam as `AxedCore.Cluster`: gives
  the rest of the codebase a place to ask "who's in the chassis?" without
  baking in single-node assumptions.
  """

  use GenServer

  @name __MODULE__

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: @name)
  end

  @doc """
  List all members of the chassis. In single-node mode, returns just this
  node.

  Each entry: %{name: atom(), state: :up | :draining | :down,
                joined_at: DateTime.t()}
  """
  @spec list() :: [map()]
  def list do
    GenServer.call(@name, :list)
  end

  @doc "Name of this member."
  @spec self_name() :: atom()
  def self_name, do: node()

  # ==========================================================================
  # GenServer
  # ==========================================================================

  @impl true
  def init(_opts) do
    state = %{
      members: [
        %{name: node(), state: :up, joined_at: DateTime.utc_now()}
      ]
    }

    {:ok, state}
  end

  @impl true
  def handle_call(:list, _from, state), do: {:reply, state.members, state}
end
