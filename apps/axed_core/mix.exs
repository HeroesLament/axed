defmodule AxedCore.MixProject do
  use Mix.Project

  def project do
    [
      app: :axed_core,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.16",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  def application do
    [
      mod: {AxedCore.Application, []},
      extra_applications: [:logger, :crypto]
    ]
  end

  defp deps do
    [
      # TOML config parsing
      {:toml, "~> 0.7"}
    ]
  end
end
