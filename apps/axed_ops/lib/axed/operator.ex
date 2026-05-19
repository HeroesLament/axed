defmodule Axed.Operator do
  @moduledoc """
  Operator API.

  This module is the surface that `axectl` and Patchbay call over Erlang
  distribution to read state and effect changes. Every function here is
  safe to call via `:rpc.call/4` from `bin/axed rpc`.

  Conventions:

    * Read functions return plain data structures suitable for printing.
    * Mutating functions emit `:audit` events to the EventBus so the
      action lands in the audit log.
    * Functions that take operator-supplied data validate it; errors
      come back as `{:error, reason}` tuples, not exceptions.
  """

  alias AxedCore.{EventBus, Members, Cluster, Config}
  alias Axed.Forwarding.Interfaces
  alias Axed.Path.Table

  # ==========================================================================
  # Read API
  # ==========================================================================

  @doc "Summary of node status — for `axectl status`."
  def status do
    %{
      version: AxedCore.version(),
      node: node(),
      uptime_seconds: uptime_seconds(),
      cluster_mode: Cluster.mode(),
      members: Members.list() |> length(),
      interfaces: %{
        total: length(Interfaces.list()),
        up: Interfaces.list() |> Enum.count(&(&1[:state] == :up))
      },
      paths: Table.count()
    }
  end

  @doc "List all interfaces — for `axectl interfaces`."
  def interfaces, do: Interfaces.list()

  @doc "Look up a single interface by name."
  def interface(name) when is_binary(name) do
    case Enum.find(Interfaces.list(), fn iface -> iface.name == name end) do
      nil -> {:error, :not_found}
      snapshot -> snapshot
    end
  end

  @doc "List members — for `axectl members`."
  def members, do: Members.list()

  @doc "Return the entire path table — for `axectl path-table`."
  def path_table, do: Table.list()

  @doc "Show the loaded config — for `axectl config show`."
  def config_show, do: Config.all()

  @doc "Tail audit log entries."
  def audit(n \\ 100), do: AxedCore.AuditLog.tail(n)

  # ==========================================================================
  # Write API
  # ==========================================================================

  @doc """
  Drain an interface — mark it for graceful shutdown.

  In 0.1.0 this is a stub that emits the audit event. Full drain semantics
  (stop accepting new links, wait for in-flight to complete, then stop)
  arrive with the propagation work.
  """
  def drain_interface(name) when is_binary(name) do
    case Interfaces.whereis(name) do
      nil ->
        {:error, :not_found}

      _pid ->
        EventBus.emit(:audit, :operator, "drain requested for #{name}", iface: name)
        :ok
    end
  end

  @doc """
  Restart an interface.

  Phase 1 limitation: reticulum_ex's InterfaceManager owns interface
  lifecycle and doesn't expose a restart API. For now operators can
  achieve the same by editing axed.toml and restarting the daemon.
  """
  def restart_interface(name) when is_binary(name) do
    EventBus.emit(:audit, :operator, "restart requested for #{name} (not supported in Phase 1)",
      iface: name
    )

    {:error, :not_supported}
  end

  # ==========================================================================
  # Internals
  # ==========================================================================

  defp uptime_seconds do
    {ms, _} = :erlang.statistics(:wall_clock)
    div(ms, 1000)
  end
end
