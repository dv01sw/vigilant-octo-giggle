Code.require_file("mix_tasks/plugin.dependencies.ex", __DIR__)
Code.require_file("mix_tasks/plugin.install.ex", __DIR__)

defmodule CaseManager.MixProject do
  use Mix.Project

  def project do
    [
      app: :case_manager,
      version: "2.3.0",
      elixir: "~> 1.20",
      name: "CaseManager",
      source_url: "https://gitlab.com/civilcasemanager/civilcasemanager",
      homepage_url: "https://gitlab.com/civilcasemanager/civilcasemanager",
      docs: &docs/0,
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      lockfile:
        if(CaseManager.PluginDependencies.files() == [],
          do: "mix.lock",
          else: CaseManager.PluginDependencies.lockfile()
        ),
      compilers: [:phoenix_live_view] ++ Mix.compilers(),
      listeners: [Phoenix.CodeReloader],
      releases: [
        case_manager: [
          overlays: ["rel/overlays", "config/overlay"],
          config_providers: [{Config.Reader, {:system, "RELEASE_ROOT", "/runtime.exs"}}]
        ]
      ],
      test_coverage: [
        ignore_modules: [
          CaseManager.FetchEvent,
          CaseManager.Release,
          ## False positives
          CaseManager.Repo,
          CaseManager.PostgresTypes,
          CaseManagerWeb.Layouts,
          CaseManagerWeb.ErrorHTML,
          CaseManager.FetchManager,
          CaseManager.FetchSupervisor
        ],
        summary: [threshold: 70]
      ],
      dialyzer: [
        plt_add_apps: [:mix],
        # Keep PLTs in one folder so CI can cache them between runs
        plt_core_path: "priv/plts",
        plt_local_path: "priv/plts"
      ]
    ]
  end

  defp docs do
    [
      main: "overview",
      logo: "priv/static/images/logo.png",
      extras: [
        "README.md",
        "ADMINISTRATION.md",
        "CONTRIBUTING.md",
        "guides/OVERVIEW.md",
        "guides/LIVEMAP.md",
        "guides/REST_API.md",
        "guides/SCHEMAS.md"
      ]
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

  def cli do
    [
      preferred_envs: [precommit: :test]
    ]
  end

  # Specifies which paths to compile per environment.
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  # Specifies your project dependencies.
  #
  # Type `mix help deps` for examples and options.
  defp deps do
    core_deps = [
      {:bcrypt_elixir, "~> 4.0"},
      {:phoenix, "~> 1.8.1"},
      {:phoenix_ecto, "~> 4.5"},
      {:ecto_sql, "~> 3.13"},
      {:db_connection, "~> 2.10.3"},
      {:ecto_enum, "~> 1.4"},
      {:ecto_watch, "~> 1.1.0"},
      {:phoenix_copy, "~> 0.1.4"},
      {:postgrex, ">= 0.0.0"},
      {:phoenix_html, "~> 4.1"},
      {:phoenix_live_reload, "~> 1.7.0", only: :dev},
      {:phoenix_live_view, "~> 1.2.0"},
      {:lazy_html, ">= 0.0.0", only: :test},
      {:esbuild, "~> 0.10", runtime: Mix.env() == :dev},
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
      {:req, "~> 0.5"},
      {:finch, "~> 0.13"},
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.0"},
      {:gettext, "~> 1.1.0"},
      {:dns_cluster, "~> 0.3.0"},
      {:bandit, "~> 1.7"},
      {:flop, "~> 0.29.2"},
      {:flop_phoenix, "~> 0.27.0"},
      {:mdex, "~> 0.15.0"},
      {:geo_postgis, "~> 3.6"},
      {:credo, "~> 1.7.17", only: [:dev, :test], runtime: false},
      {:sobelow, "~> 0.14", only: [:dev, :test], runtime: false, warn_if_outdated: true},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:csv, "~> 3.2.1"},
      {:phoenix_live_dashboard, "~> 0.9.0"},
      {:phoenix_html_sanitizer, "~> 1.2"},
      {:tz, "~> 0.28.1"},
      {:emojix, "~> 0.4.0"},
      {:mock, "~> 0.3.0", only: :test},
      # mock pins meck ~> 0.9.2, which does not compile on OTP 29
      {:meck, "~> 1.3", only: :test, override: true},
      {:ezstd, "~> 1.2"},
      {:mix_test_watch, "~> 1.0", only: [:dev, :test], runtime: false},
      {:mime, "~> 2.0"},
      {:appsignal_phoenix, "~> 2.0"},
      {:html_entities, "~> 0.5.2"},
      {:image, "~> 1.3.0"},
      {:permit, "~> 0.4.0"},
      {:permit_ecto, "~> 0.3.0"},
      {:permit_phoenix, "~> 0.5.0"},
      {:ex_cldr_dates_times, "~> 2.0"},
      {:ex_doc, "~> 0.40.0", runtime: false, override: true, warn_if_outdated: true},
      {:wallaby, "~> 0.30", runtime: false, only: :test},
      {:jason, "~> 1.4"}
    ]

    CaseManager.PluginDependencies.merge(core_deps, CaseManager.PluginDependencies.files())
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
        "compile",
        "cmd --cd assets npm ci",
        &ensure_static_asset_dirs/1,
        "phx.copy default",
        "tailwind case_manager",
        "esbuild case_manager"
      ],
      "assets.build.ci": [
        "cmd --cd assets npm ci",
        &ensure_static_asset_dirs/1,
        "phx.copy default",
        "tailwind case_manager",
        "esbuild case_manager"
      ],
      "assets.build.wallaby": [
        "cmd --cd assets npm ci",
        &ensure_static_asset_dirs/1,
        "phx.copy default",
        "tailwind case_manager",
        "esbuild case_manager --alias:mapbox-gl=./tests/support/mapbox_stub.js"
      ],
      "assets.deploy": [
        "cmd --cd assets npm ci",
        &ensure_static_asset_dirs/1,
        "tailwind case_manager --minify",
        "esbuild case_manager --minify --metafile=meta.json --main-fields=module,main",
        "phx.copy default",
        "phx.digest"
      ],
      precommit: [
        "compile --warning-as-errors",
        "deps.unlock --unused",
        "format",
        "credo --all",
        "test --stale"
      ],
      docs: ["docs", &copy_images/1]
    ]
  end

  defp ensure_static_asset_dirs(_) do
    "priv/static/assets"
    |> Path.expand(__DIR__)
    |> File.mkdir_p!()
  end

  defp copy_images(_) do
    File.rm_rf!("doc/screenshots")
    File.cp_r!("priv/static/screenshots", "doc/screenshots")
  end
end
