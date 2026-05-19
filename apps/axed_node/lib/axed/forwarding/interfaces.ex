defmodule Axed.Forwarding.Interfaces do
  @moduledoc """
  Operator-facing view over reticulum_ex's interface table.

  In Phase 1 of the reticulum_ex integration, `RNS.InterfaceManager` owns
  interface lifecycle: it spawns interface processes, tracks them in the
  `:interfaces` ETS table, and reaps them on exit. We don't supervise
  individual interfaces ourselves; we read RNS's state and expose it.

  Later phases may move some of this responsibility back into axed,
  but the operator API surface (`list/0`, `whereis/1`, snapshot shape)
  is stable across that migration — call sites don't change.
  """

  require Logger

  @doc "List all interfaces with their snapshots."
  @spec list() :: [map()]
  def list do
    rns_interfaces()
    |> Enum.map(&snapshot/1)
  end

  @doc "Look up an interface PID by id."
  @spec whereis(String.t()) :: pid() | nil
  def whereis(id) when is_binary(id) do
    case safe_find(id) do
      {:ok, record} -> RNS.Interface.pid(record)
      _ -> nil
    end
  end

  # ==========================================================================
  # Internals
  # ==========================================================================

  defp rns_interfaces do
    RNS.InterfaceManager.all()
  rescue
    _ -> []
  catch
    _, _ -> []
  end

  defp safe_find(id) do
    RNS.InterfaceManager.find(id)
  rescue
    _ -> {:error, :not_running}
  catch
    _, _ -> {:error, :not_running}
  end

  defp snapshot(record) do
    pid = RNS.Interface.pid(record)
    id = RNS.Interface.id(record)

    %{
      name: id,
      type: infer_type(id),
      state: pid_state(pid),
      pid: pid,
      mode: RNS.Interface.mode(record),
      virtual: RNS.Interface.virtual(record),
      # Stats not yet exposed by reticulum_ex — placeholders for Patchbay.
      rx_packets: 0,
      rx_bytes: 0,
      tx_packets: 0,
      tx_bytes: 0,
      drops: 0,
      errors: 0,
      bind: bind_from_id(id),
      meta: nil
    }
  end

  defp pid_state(pid) when is_pid(pid) do
    if Process.alive?(pid), do: :up, else: :down
  end

  defp pid_state(_), do: :down

  defp infer_type("TCPClient" <> _), do: :tcp_client
  defp infer_type("TCPServer" <> _), do: :tcp_server
  defp infer_type(_), do: :unknown

  defp bind_from_id(id) do
    case String.split(id, "@", parts: 2) do
      [_, bind] -> bind
      _ -> ""
    end
  end
end
