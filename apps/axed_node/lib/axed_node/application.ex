defmodule AxedNode.Application do
  @moduledoc """
  axed_node is the switch itself.

  Three subtrees, each a separate supervisor:

    * `Axed.Control` — control plane. Path table, peer registry, config.
      Latency-tolerant, must-not-lose-state. Updated by announces and
      operator actions, consulted by forwarding.

    * `Axed.Forwarding` — forwarding plane. Per-interface supervisors,
      RX/TX loops, the actual movement of packets. Latency-sensitive.
      Never blocks on the control plane.

    * Operator API lives in `axed_ops`, but `axed_node` exposes the
      read APIs (`Axed.Operator.Snapshot`) that the API surface and
      Patchbay consume.

  This separation comes straight from AXE/AXD-301: control and forwarding
  are different planes with different scheduling and reliability needs.
  We're single-node today; the three-subtree shape is preserved so that
  scaling out per-plane later doesn't require restructuring.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      Axed.Control.Supervisor,
      Axed.Forwarding.Supervisor
    ]

    opts = [strategy: :one_for_one, name: AxedNode.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
