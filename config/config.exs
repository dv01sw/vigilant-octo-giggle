# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
#
# This configuration file is loaded before any dependency and
# is restricted to this project.

# General application configuration
import Config

config :case_manager, :scopes,
  user: [
    default: true,
    module: CaseManager.Accounts.Scope,
    assign_key: :current_scope,
    access_path: [:user, :id],
    schema_key: :user_id,
    schema_type: :id,
    schema_table: :users,
    test_data_fixture: CaseManager.AccountsFixtures,
    test_setup_helper: :register_and_log_in_user
  ]

config :elixir, :time_zone_database, Tz.TimeZoneDatabase

config :case_manager,
  ecto_repos: [CaseManager.Repo, CaseManager.LivePositionsRepo],
  generators: [timestamp_type: :utc_datetime]

config :case_manager, :service_configs, []
config :case_manager, :local_uploads_dir, "/priv/static/uploads"

# Configures the endpoint
config :case_manager, CaseManagerWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: CaseManagerWeb.ErrorHTML, json: CaseManagerWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: CaseManager.PubSub,
  live_view: [signing_salt: "JMFVodia"]

# Configures the mailer
#
# By default it uses the "Local" adapter which stores the emails
# locally. You can see the emails in your browser, at "/dev/mailbox".
#
# For production it's recommended to configure a different adapter
# at the `config/runtime.exs`.
config :case_manager, CaseManager.Mailer, adapter: Swoosh.Adapters.Local

# Configure esbuild (the version is required)
plugin_hooks =
  if File.exists?(Path.expand("../assets/js/plugin_hooks.private.js", __DIR__)),
    do: "./js/plugin_hooks.private.js",
    else: "./js/plugin_hooks.js"

config :esbuild,
  version: "0.25.4",
  case_manager: [
    args:
      ~w(js/app.js js/init.js --bundle --target=es2022 --outdir=../priv/static/assets/js --external:/fonts/* --external:/images/* --public-path=/assets/ --alias:@=.) ++
        ["--alias:ccm-plugin-hooks=#{plugin_hooks}"],
    cd: Path.expand("../assets", __DIR__),
    env: %{
      "NODE_PATH" => [
        Path.expand("../assets/node_modules", __DIR__),
        Path.expand("../deps", __DIR__),
        Mix.Project.build_path()
      ]
    }
  ]

# Configure tailwind (the version is required). Plugin installation generates a
# private wrapper with literal source paths because Tailwind does not descend into
# git-ignored directories from a parent @source.
tailwind_input =
  if File.exists?(Path.expand("../assets/css/app.plugins.css", __DIR__)),
    do: "assets/css/app.plugins.css",
    else: "assets/css/app.css"

config :tailwind,
  version: "4.1.7",
  case_manager: [
    args: [
      "--input=#{tailwind_input}",
      "--output=priv/static/assets/main.css"
    ],
    cd: Path.expand("..", __DIR__)
  ]

# Copy additional assets
config :phoenix_copy,
  default: [
    source: Path.expand("../assets/map_data/", __DIR__),
    destination: Path.expand("../priv/static/assets/map_data/", __DIR__),
    debounce: 100
  ]

# Configures Elixir's Logger
config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id, :context]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

config :flop, repo: CaseManager.Repo

config :appsignal, :config,
  filter_session_data: [
    "name",
    "email",
    "api_token",
    "token",
    "user_token",
    "_csrf_token",
    "password"
  ]

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"

# Import optional service and datasource worker config in dev or prod only
if config_env() in [:dev, :prod] do
  if File.exists?("config/overlay/runtime.exs") do
    import_config "overlay/runtime.exs"
  else
    IO.puts(:stderr, """
    No optional service or datasource worker configuration found.
    Create config/overlay/runtime.exs to enable upload variant generation
    or datasource workers. See config/overlay/runtime.exs.EXAMPLE.
    """)
  end
end
