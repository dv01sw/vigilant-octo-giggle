defmodule CaseManager.MixProject do
  use Mix.Project

  def project do
    [
      app: :case_manager,
      ## Careful the version is currently in a path in the docker file
      version: "2.0.0",
      elixir: "~> 1.14",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      releases: [
        case_manager: [
          overlays: "config/dynamic",
          config_providers: [{Config.Reader, {:system, "RELEASE_ROOT", "/runtime.exs"}}]
        ]
      ],
      test_coverage: [
        ignore_modules: [
          CaseManager.FetchEvent,
          CaseManager.Release,
          CaseManager.SentryFinchHTTPClient,
          ## False positives
          CaseManager.Repo,
          CaseManager.PostgresTypes,
          CaseManagerWeb.Layouts,
          CaseManagerWeb.ErrorHTML,
          CaseManager.FetchManager,
          CaseManager.FetchSupervisor
        ],
        summary: [threshold: 60]
      ],
      dialyzer: [plt_add_apps: [:mix]]
    ]
  end

  # Configuration for the OTP application.
  #
  # Type `mix help compile.app` for more information.
  def application do
    [
      mod: {CaseManager.Application, []},
      extra_applications: [:logger, :runtime_tools]
    ]
  end

  # Specifies which paths to compile per environment.
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  # Specifies your project dependencies.
  #
  # Type `mix help deps` for examples and options.
  defp deps do
    [
      {:bcrypt_elixir, "~> 3.0"},
      {:phoenix, "~> 1.7.11"},
      {:phoenix_ecto, "~> 4.5"},
      {:ecto_sql, "~> 3.10"},
      {:ecto_enum, "~> 1.4"},
      {:ecto_watch, git: "https://gitlab.com/civilmrcc/ecto_watch.git", branch: "main"},
      {:phoenix_copy, "~> 0.1.4"},
      {:postgrex, ">= 0.0.0"},
      {:phoenix_html, "~> 4.1"},
      {:phoenix_live_reload, "~> 1.6.0", only: :dev},
      {:phoenix_live_view, "== 1.0.17", override: true},
      # Don't need to upgrade, the next live view version is moving a way from floki.
      {:floki, "== 0.37.1", only: :test},
      {:esbuild, "~> 0.8", runtime: Mix.env() == :dev},
      {:tailwind, "~> 0.3", runtime: Mix.env() == :dev},
      {:heroicons,
       github: "tailwindlabs/heroicons",
       tag: "v2.2.0",
       sparse: "optimized",
       app: false,
       compile: false,
       depth: 1},
      {:materialdesignicons,
       github: "Templarian/MaterialDesign", sparse: "svg", app: false, compile: false, depth: 1},
      {:swoosh, "~> 1.5"},
      {:finch, "~> 0.13"},
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.0"},
      {:gettext, "~> 0.26"},
      {:dns_cluster, "~> 0.2.0"},
      {:bandit, "~> 1.7"},
      {:slack_elixir, "~> 1.2.0"},
      {:flop_phoenix, "~> 0.25.1"},
      {:earmark, "== 1.4.45"},
      {:geo_postgis, "~> 3.6"},
      {:credo, "~> 1.7.7", only: [:dev, :test], runtime: false},
      {:sobelow, "~> 0.14.0", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:csv, "~> 3.2.1"},
      {:phoenix_live_dashboard, "~> 0.8.7"},
      {:phoenix_html_sanitizer, "~> 1.2"},
      {:sentry, "~> 11.0"},
      {:tz, "~> 0.28.1"},
      {:emojix, "~> 0.4.0"},
      {:mock, "~> 0.3.0", only: :test},
      {:vix, "~> 0.23"},
      {:ezstd, "~> 1.2"},
      {:mix_test_watch, "~> 1.0", only: [:dev, :test], runtime: false},
      {:mime, "~> 2.0"},
      {:appsignal_phoenix, "~> 2.0"}
    ]
  end

  # Aliases are shortcuts or tasks specific to the current project.
  # For example, to install project dependencies and perform other setup tasks, run:
  #
  #     $ mix setup
  #
  # See the documentation for `Mix` for more info on aliases.
  defp aliases do
    [
      setup: ["deps.get", "ecto.setup", "assets.setup", "assets.build"],
      "ecto.setup": ["ecto.create", "ecto.migrate", "run priv/repo/seeds.exs"],
      "ecto.reset": ["ecto.drop", "ecto.setup"],
      test: ["ecto.create --quiet", "ecto.migrate --quiet", "test"],
      "assets.setup": ["tailwind.install --if-missing", "esbuild.install --if-missing"],
      "assets.build": [
        "cmd --cd assets npm ci",
        "phx.copy default",
        "tailwind case_manager",
        "esbuild case_manager"
      ],
      "assets.deploy": [
        "cmd --cd assets npm ci",
        "tailwind case_manager --minify",
        "esbuild case_manager --minify --metafile=meta.json --main-fields=module,main",
        "phx.copy default",
        "phx.digest"
      ]
    ]
  end
end
