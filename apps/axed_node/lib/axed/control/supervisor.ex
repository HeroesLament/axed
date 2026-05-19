defmodule Axed.Control.Supervisor do
  @moduledoc """
  The control plane subtree.

  Owns the path table, peer registry (when added), and any other state
  that's "what we know about the network." Survives interface failures;
  is the source of truth that the forwarding plane consults.
  """

  use Supervisor

  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      Axed.Path.Table
      # Future: Axed.Peer.Registry, Axed.Announce.Processor, etc.
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
