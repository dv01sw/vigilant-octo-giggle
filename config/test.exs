import Config

config :case_manager, :map_box_token, "test-token"

config :case_manager, :local_uploads_dir, Path.expand("../priv/static/uploads", __DIR__)

# Only in tests, remove the complexity from the password hashing algorithm
config :bcrypt_elixir, :log_rounds, 1

# Configure your database
#
# The MIX_TEST_PARTITION environment variable can be used
# to provide built-in test partitioning in CI environment.
# Run `mix help test` for more information.
config :case_manager, CaseManager.Repo,
  username: System.get_env("POSTGRES_USER") || System.get_env("PGUSER") || "casemanager",
  password: System.get_env("POSTGRES_PASSWORD") || System.get_env("PGPASSWORD") || "casemanager",
  database:
    System.get_env("POSTGRES_DB") || "casemanager_test#{System.get_env("MIX_TEST_PARTITION")}",
  hostname: System.get_env("POSTGRES_HOST") || "localhost",
  port: System.get_env("POSTGRES_PORT") || 5432,
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2,
  types: CaseManager.PostgresTypes

# We use the dev db for testing the position schemes
config :case_manager, CaseManager.LivePositionsRepo,
  username: System.get_env("POSTGRES_USER") || System.get_env("PGUSER") || "casemanager",
  password: System.get_env("POSTGRES_PASSWORD") || System.get_env("PGPASSWORD") || "casemanager",
  database:
    System.get_env("POSTGRES_DB") || "sarchive_pos_test#{System.get_env("MIX_TEST_PARTITION")}",
  hostname: System.get_env("POSTGRES_HOST") || "localhost",
  port: System.get_env("POSTGRES_PORT") || 5432,
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2,
  types: CaseManager.PostgresTypes

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :case_manager, CaseManagerWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "Fnpa7Af4poHa7oaXmmXZrP65Lta+fjwvca4An9s7X/aqBgkW4Z5PEBeMXXVnAnnS",
  server: true

# In test we don't send emails.
config :case_manager, CaseManager.Mailer, adapter: Swoosh.Adapters.Test

# Disable swoosh api client as it is only required for production adapters.
config :swoosh, :api_client, false

# Print only warnings and errors during test
# config :logger, level: :debug
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Enable helpful, but potentially expensive runtime checks
config :phoenix_live_view,
  enable_expensive_runtime_checks: true

config :wallaby,
  otp_app: :case_manager,
  chromedriver: [
    path: System.get_env("WALLABY_CHROMEDRIVER_PATH") || "chromedriver",
    binary: System.get_env("WALLABY_CHROME_BINARY"),
    headless: true,
    capabilities: %{
      chromeOptions: %{
        args: [
          "--no-sandbox",
          "--disable-dev-shm-usage",
          "--disable-gpu",
          "window-size=1280,800",
          "--enable-webgl",
          "--ignore-gpu-blocklist"
        ]
      }
    }
  ],
  js_logger: :stder,
  screenshot_dir: "_build/screenshots"

# Warn when a query passed to Flop already has an ORDER BY clause
config :flop, diagnostics: true
