defmodule AxedOps.Application do
  @moduledoc """
  Operator API surface.

  axectl and Patchbay both call into `Axed.Operator.*` modules over Erlang
  distribution. This app's supervision tree is mostly empty — the operator
  API is a set of functions, not a process. We do start an `Upgrade` worker
  for managing in-progress releases.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      Axed.Operator.Upgrade
    ]

    opts = [strategy: :one_for_one, name: AxedOps.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
