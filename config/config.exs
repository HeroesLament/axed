import Config

# Compile-time config for all apps in the umbrella.
# Runtime config lives in config/runtime.exs.

config :logger, :default_formatter,
  format: "$time [$level] $metadata$message\n",
  metadata: [:application, :module]

# Force local build of bz2_ex's Rust NIF — upstream is missing the
# aarch64-apple-darwin precompiled artifact. Remove this when the
# upstream release has the binary uploaded.
config :rustler_precompiled, :force_build, bz2_ex: true

# Per-environment overrides
import_config "#{config_env()}.exs"
