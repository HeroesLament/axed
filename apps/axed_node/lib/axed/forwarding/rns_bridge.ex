defmodule Axed.Forwarding.RNSBridge do
  @moduledoc """
  Bridges axed config to reticulum_ex.

  Phase 1 of the reticulum_ex integration: rather than parsing
  reticulum_ex.toml separately, we read `[[interfaces]]` from axed.toml
  and build an `RNS.Config` record that we hand to `RNS.Reticulum`.

  This means:
    * Operators edit one file (axed.toml).
    * Reticulum's own interface lifecycle (RNS.InterfaceManager) is
      authoritative — it owns the ETS table, it spawns interface processes.
    * Our `Axed.Forwarding.Interfaces` becomes a view layer over
      `RNS.InterfaceManager.all/1`.

  ## Phase 1 supported interface types

  Only `tcp_client` and `tcp_server`. reticulum_ex doesn't have a UDP
  interface yet. Adding one is a follow-up.
  """

  use GenServer
  require Logger

  alias AxedCore.{Config, EventBus}

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    Process.flag(:trap_exit, true)
    config = build_rns_config()

    case RNS.Reticulum.start_link(config, wait: true) do
      {:ok, rns_pid} ->
        EventBus.emit(:info, :system, "reticulum_ex started", pid: inspect(rns_pid))
        Process.send_after(self(), :announce_initial_interfaces, 250)
        {:ok, %{rns_pid: rns_pid}}

      {:error, reason} ->
        Logger.error("failed to start RNS.Reticulum: #{inspect(reason)}")
        {:stop, reason}
    end
  end

  @impl true
  def handle_info(:announce_initial_interfaces, state) do
    for record <- safe_rns_interfaces() do
      id = RNS.Interface.id(record)
      EventBus.emit(:info, :iface, "#{id} state up", id: id)
    end

    {:noreply, state}
  end

  def handle_info({:EXIT, _pid, reason}, state) do
    Logger.error("RNS.Reticulum exited: #{inspect(reason)}")
    {:stop, reason, state}
  end

  def handle_info(_msg, state), do: {:noreply, state}

  # ==========================================================================
  # Config translation
  # ==========================================================================

  defp build_rns_config do
    interfaces = Config.get([:interfaces], [])
    transport = Config.get([:transport, :enabled], false)

    rns_interfaces =
      interfaces
      |> Enum.map(&translate_interface/1)
      |> Enum.reject(&is_nil/1)

    data_directory = Path.join(Config.data_dir(), "rns")
    File.mkdir_p!(data_directory)

    RNS.Config.new(
      interfaces: rns_interfaces,
      transport: transport,
      data_directory: data_directory
    )
  end

  defp translate_interface(%{"name" => name, "type" => "tcp_client"} = config) do
    params =
      %{
        "host" => Map.fetch!(config, "host"),
        "port" => Map.fetch!(config, "port")
      }
      |> maybe_put("ipv6", config["ipv6"])
      |> maybe_put("mode", config["mode"])

    Logger.info("translated #{name} → RNS.Interface.TCPClient")
    {RNS.Interface.TCPClient, params}
  end

  defp translate_interface(%{"name" => name, "type" => "tcp_server"} = config) do
    params =
      %{"port" => Map.fetch!(config, "port")}
      |> maybe_put("mode", config["mode"])

    Logger.info("translated #{name} → RNS.Interface.TCPServer")
    {RNS.Interface.TCPServer, params}
  end

  defp translate_interface(%{"name" => name, "type" => type}) do
    Logger.warning("interface #{name}: type #{inspect(type)} not supported in Phase 1; skipping")
    nil
  end

  defp translate_interface(other) do
    Logger.warning("malformed interface entry: #{inspect(other)}")
    nil
  end

  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)

  # ==========================================================================
  # Helpers
  # ==========================================================================

  defp safe_rns_interfaces do
    RNS.InterfaceManager.all()
  rescue
    _ -> []
  catch
    _, _ -> []
  end
end
