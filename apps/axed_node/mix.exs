defmodule AxedNode.MixProject do
  use Mix.Project

  def project do
    [
      app: :axed_node,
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
      mod: {AxedNode.Application, []},
      extra_applications: [:logger]
    ]
  end

  defp deps do
    [
      {:axed_core, in_umbrella: true},
      {:rns, git: "https://codeberg.org/heroeslament/reticulum_ex.git", branch: "feat/announce-forwarding"},
      {:rustler, ">= 0.0.0", optional: true}
    ]
  end
end
