defmodule Axed.MixProject do
  use Mix.Project

  @version "0.1.0"

  def project do
    [
      apps_path: "apps",
      version: @version,
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      releases: releases(),
      aliases: aliases()
    ]
  end

  defp deps do
    [
      # Umbrella-wide dev/test tooling. App-specific deps live in each app.
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev], runtime: false},
      {:ex_doc, "~> 0.34", only: :dev, runtime: false}
    ]
  end

  defp releases do
    [
      axed: [
        version: @version,
        applications: [
          axed_core: :permanent,
          axed_node: :permanent,
          axed_ops:  :permanent,
          # axed_tui ships in the release but is *not* started automatically.
          # Patchbay is invoked via `bin/axed eval Patchbay.run/0` or via axectl.
          axed_tui:  :load
        ],
        include_erts: true,
        strip_beams: false,
        steps: [:assemble, :tar]
      ]
    ]
  end

  defp aliases do
    [
      # Convenience: build a release ready for packaging.
      "release.linux": ["release axed"],
      # Run all tests across apps.
      test: ["cmd --app axed_core mix test", "cmd --app axed_node mix test", "cmd --app axed_ops mix test"]
    ]
  end
end
