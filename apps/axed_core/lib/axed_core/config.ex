defmodule AxedCore.Config do
  @moduledoc """
  Loads and exposes axed configuration from axed.toml.

  Config is loaded once at boot. Live reload via `reload/0` will come later;
  for 0.1.0 a config change is "edit the file, restart the node" or "edit and
  the next hot upgrade picks it up."
  """

  use GenServer
  require Logger

  @name __MODULE__

  # ==========================================================================
  # Client API
  # ==========================================================================

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: @name)
  end

  @doc "Returns the entire loaded config map."
  @spec all() :: map()
  def all, do: GenServer.call(@name, :all)

  @doc """
  Fetch a top-level section or nested key.

      iex> AxedCore.Config.get([:node, :name])
      "axed-1"
  """
  @spec get([atom() | String.t()], term()) :: term()
  def get(path, default \\ nil) when is_list(path) do
    GenServer.call(@name, {:get, path, default})
  end

  @doc "Path to the axed data directory (e.g. /var/lib/axed)."
  @spec data_dir() :: Path.t()
  def data_dir do
    Application.get_env(:axed_core, :data_dir, default_data_dir())
  end

  # ==========================================================================
  # GenServer
  # ==========================================================================

  @impl true
  def init(_opts) do
    config = load_config()
    ensure_data_dir!()
    Logger.info("config loaded; data_dir=#{data_dir()}")
    {:ok, config}
  end

  @impl true
  def handle_call(:all, _from, config), do: {:reply, config, config}

  def handle_call({:get, path, default}, _from, config) do
    {:reply, get_in_config(config, path, default), config}
  end

  # ==========================================================================
  # Internals
  # ==========================================================================

  defp load_config do
    case Application.get_env(:axed_core, :config_path) do
      nil ->
        Logger.info("no axed.toml configured; using defaults")
        defaults()

      path ->
        case Toml.decode_file(path) do
          {:ok, parsed} ->
            Logger.info("loaded config from #{path}")
            deep_merge(defaults(), parsed)

          {:error, reason} ->
            Logger.error("failed to load #{path}: #{inspect(reason)}; using defaults")
            defaults()
        end
    end
  end

  defp defaults do
    %{
      "node" => %{
        "name" => System.get_env("AXED_NODE_NAME") || "axed-1"
      },
      "interfaces" => [],
      "operator" => %{
        "audit_log" => true
      }
    }
  end

  defp get_in_config(config, path, default) do
    keys = Enum.map(path, &to_string/1)

    case get_in(config, keys) do
      nil -> default
      value -> value
    end
  end

  defp deep_merge(left, right) when is_map(left) and is_map(right) do
    Map.merge(left, right, fn _k, l, r -> deep_merge(l, r) end)
  end

  defp deep_merge(_left, right), do: right

  defp ensure_data_dir! do
    dir = data_dir()

    case File.mkdir_p(dir) do
      :ok -> :ok
      {:error, reason} ->
        Logger.warning("could not create data_dir #{dir}: #{inspect(reason)}")
    end
  end

  defp default_data_dir do
    # Dev default: ./data relative to wherever axed is running.
    Path.join(File.cwd!(), "data")
  end
end
