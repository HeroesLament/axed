defmodule Axed.Forwarding.Supervisor do
  @moduledoc """
  The forwarding plane subtree.

  Hosts:

    * `Axed.Forwarding.Interfaces` — a DynamicSupervisor; each child is
      a per-interface supervisor owning an interface's RX/TX processes.

    * `Axed.Forwarding.Registry` — a Registry mapping interface name to
      the interface state PID, for cluster-shape compatibility. (In
      single-node mode this is just a local Registry; in chassis mode
      the registry layer is what allows queries like "which member owns
      eth-udp-0?")

  Interfaces are added/removed dynamically via the operator API. None are
  started by default; they're configured in axed.toml and launched after
  config load.
  """

  use Supervisor

  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      {Registry, keys: :unique, name: Axed.Forwarding.Registry},
      {DynamicSupervisor, name: Axed.Forwarding.Interfaces, strategy: :one_for_one},
      Axed.Forwarding.RNSBridge
    ]

    Supervisor.init(children, strategy: :rest_for_one)
  end
end
