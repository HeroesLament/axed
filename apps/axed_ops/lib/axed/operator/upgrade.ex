defmodule Axed.Operator.Upgrade do
  @moduledoc """
  Wraps OTP's `release_handler` for live release upgrades.

  Called by `axectl upgrade <version>` via RPC. Returns ok/error so the
  Debian postinst can decide whether to fall back to `systemctl restart`.

  The flow:

    1. operator runs `apt install axed=<new>` — new release lands on disk
       at /opt/axed/releases/<new>/.
    2. postinst runs `axectl upgrade <new>`.
    3. axectl rpc's `Axed.Operator.Upgrade.install/1`.
    4. We call `release_handler:unpack_release`, `install_release`,
       `make_permanent`. If any step fails, return {:error, reason}.
    5. postinst inspects the return; on error, falls back to restart.

  ## Today

  This is the operator-facing surface. The actual release_handler calls
  work, but appup discipline (every state-changing module having a real
  `code_change/3`) is the rest of the work. For 0.1.0 → 0.1.x, all upgrades
  are likely to be no-state-change and trivially relup-able. As soon as
  state shapes start changing, the appup files need to keep up.
  """

  use GenServer
  require Logger

  alias AxedCore.EventBus

  @name __MODULE__

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: @name)
  end

  @doc """
  Install and make permanent a release version that's already been unpacked
  to /opt/axed/releases/<version>/.

  Returns {:ok, version} on success, {:error, reason} on any step's failure.
  """
  @spec install(String.t()) :: {:ok, String.t()} | {:error, term()}
  def install(version) when is_binary(version) do
    GenServer.call(@name, {:install, version}, :infinity)
  end

  @doc "Currently running release version, per `release_handler`."
  @spec current_version() :: String.t() | nil
  def current_version do
    case :release_handler.which_releases(:permanent) do
      [{_name, vsn, _apps, _state} | _] -> List.to_string(vsn)
      _ -> nil
    end
  rescue
    _ -> nil
  end

  # ==========================================================================
  # GenServer
  # ==========================================================================

  @impl true
  def init(_), do: {:ok, %{}}

  @impl true
  def handle_call({:install, version}, _from, state) do
    EventBus.emit(:audit, :operator, "upgrade requested to #{version}", version: version)
    result = do_install(version)

    case result do
      {:ok, _} ->
        EventBus.emit(:audit, :operator, "upgrade to #{version} succeeded", version: version)

      {:error, reason} ->
        EventBus.emit(:error, :operator, "upgrade to #{version} failed: #{inspect(reason)}",
          version: version,
          reason: reason
        )
    end

    {:reply, result, state}
  end

  defp do_install(version) do
    vsn = String.to_charlist(version)

    with {:ok, _} <- safe(fn -> :release_handler.unpack_release(vsn) end),
         {:ok, _, _} <- safe(fn -> :release_handler.install_release(vsn) end),
         :ok <- safe(fn -> :release_handler.make_permanent(vsn) end) do
      {:ok, version}
    else
      {:error, _} = err -> err
      other -> {:error, other}
    end
  end

  defp safe(fun) do
    fun.()
  rescue
    e -> {:error, {:exception, e}}
  catch
    kind, reason -> {:error, {kind, reason}}
  end
end
