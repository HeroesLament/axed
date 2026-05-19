defmodule AxedCore.Cluster do
  @moduledoc """
  Cluster coordination — currently a single-node stub.

  This module exists so the rest of the codebase can ask cluster-shaped
  questions (am I the leader for X? who are the members?) without anywhere
  in the call graph assuming there's only one node.

  When virtual chassis support lands, this module gets a real
  implementation (Khepri or Mnesia-backed) without changes to call sites.

  ## Today

      AxedCore.Cluster.leader?()           # => true
      AxedCore.Cluster.leader?(:any_key)   # => true
      AxedCore.Cluster.mode()              # => :single_node
  """

  use GenServer

  @name __MODULE__

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: @name)
  end

  @doc """
  Returns true if this node should perform leader-elected work.

  In single-node mode, always true. In chassis mode, true only when this
  member holds the lease for the given key (or for cluster-wide leadership
  when no key is given).
  """
  @spec leader?(term()) :: boolean()
  def leader?(_key \\ :global), do: true

  @doc "Returns the current cluster mode."
  @spec mode() :: :single_node | :chassis
  def mode, do: :single_node

  # ==========================================================================
  # GenServer
  # ==========================================================================

  @impl true
  def init(_opts), do: {:ok, %{mode: :single_node}}
end
