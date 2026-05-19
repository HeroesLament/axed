import Config

# Runtime configuration. This is the bridge between the operator's
# axed.toml file and the running release.
#
# Resolution order for axed.toml (applies in both dev and prod):
#   1. $AXED_CONFIG environment variable (explicit)
#   2. $AXED_CONFIG_PATH environment variable (alternate name)
#   3. /etc/axed/axed.toml (production Linux install)
#   4. ./axed.toml relative to working directory (dev)
#
# If none of those resolve, axed boots with built-in defaults
# (single node, name "axed-1", no interfaces). This is fine for
# `iex -S mix` smoke testing but not for any real deployment.

config_path =
  System.get_env("AXED_CONFIG") ||
    System.get_env("AXED_CONFIG_PATH") ||
    Enum.find(
      ["/etc/axed/axed.toml", Path.join(File.cwd!(), "axed.toml")],
      &File.exists?/1
    )

if config_path do
  config :axed_core, :config_path, config_path
end

# Data directory resolution (DETS persistence, audit logs, RNS state).
#   1. $AXED_DATA_DIR environment variable
#   2. /var/lib/axed in prod
#   3. AxedCore.Config.default_data_dir/0 fallback in dev
data_dir =
  System.get_env("AXED_DATA_DIR") ||
    if config_env() == :prod, do: "/var/lib/axed", else: nil

if data_dir do
  config :axed_core, :data_dir, data_dir
end

# Run directory (PID files, runtime sockets — prod only by default).
run_dir =
  System.get_env("AXED_RUN_DIR") ||
    if config_env() == :prod, do: "/run/axed", else: nil

if run_dir do
  config :axed_core, :run_dir, run_dir
end
