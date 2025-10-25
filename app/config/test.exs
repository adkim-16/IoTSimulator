import Config

# Configure your database
#
# The MIX_TEST_PARTITION environment variable can be used
# to provide built-in test partitioning in CI environment.
# Run `mix help test` for more information.
config :app_backend, AppBackend.Repo,
  username: "postgres",
  password: "postgres",
  hostname: System.get_env("DB_HOST") || "postgres",
  database: "app_backend_test#{System.get_env("MIX_TEST_PARTITION")}",
  # flexible for both local and docker compose ( works in docker and works locally if you set the DB_HOST environment variable)
  ## Before (with localhost):
  ## When running tests inside a Docker container, localhost refers to the container itself, not the PostgreSQL service
  # This caused connection errors: tcp connect (localhost:5432): connection refused - :econnrefused
  ## After (with Docker-aware hostname):
  # When running in Docker Compose, it uses DB_HOST environment variable or defaults to "postgres" (the Docker Compose service name)
  # When running locally outside Docker, you can set DB_HOST=localhost or it falls back to "postgres"

  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :app_backend, AppWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "asGn8LlCnLwn/bkFJ7WtGEKqPKfyczHAhlbGl67vaju9qjxNTCp0S4jWFpUWB/ad",
  server: false

# In test we don't send emails
config :app_backend, AppBackend.Mailer, adapter: Swoosh.Adapters.Test

# Disable swoosh api client as it is only required for production adapters
config :swoosh, :api_client, false

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime
