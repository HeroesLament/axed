defmodule AxedCore.Application do
  @moduledoc """
  axed_core is the substrate shared by all axed processes.

  It owns:
    * Configuration loading (axed.toml)
    * The system event bus
    * The audit log
    * Cluster-shape stubs (single-node today, ready for chassis later)

  No networking and no protocol logic lives here. That's axed_node's job.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      AxedCore.Config,
      AxedCore.EventBus,
      AxedCore.AuditLog,
      AxedCore.Cluster,
      AxedCore.Members
    ]

    opts = [strategy: :one_for_one, name: AxedCore.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
