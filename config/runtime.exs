import Config

# Runtime configuration. This is the bridge between the operator's
# axed.toml file and the running release.
#
# Resolution order for axed.toml:
#   1. $AXED_CONFIG environment variable (explicit)
#   2. /etc/axed/axed.toml (production Linux install)
#   3. ./axed.toml relative to release root (dev)
#
# In dev, none of these need to exist — we boot with built-in defaults.

if config_env() == :prod do
  config_path =
    System.get_env("AXED_CONFIG") ||
      Enum.find(
        ["/etc/axed/axed.toml", Path.join(File.cwd!(), "axed.toml")],
        &File.exists?/1
      )

  if config_path do
    config :axed_core, :config_path, config_path
  end

  config :axed_core, :data_dir, System.get_env("AXED_DATA_DIR") || "/var/lib/axed"
  config :axed_core, :run_dir,  System.get_env("AXED_RUN_DIR")  || "/run/axed"
end
