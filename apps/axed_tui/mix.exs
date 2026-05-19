defmodule AxedTui.MixProject do
  use Mix.Project

  def project do
    [
      app: :axed_tui,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.16",
      start_permanent: false,
      deps: deps()
    ]
  end

  def application do
    [
      # Patchbay is not started automatically. The TUI is invoked
      # explicitly via `bin/patchbay` or `axectl tui`.
      extra_applications: [:logger]
    ]
  end

  defp deps do
    [
      {:axed_core, in_umbrella: true},
      {:axed_node, in_umbrella: true},
      {:axed_ops,  in_umbrella: true},
      {:owl, "~> 0.12"}
    ]
  end
end
