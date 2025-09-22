defmodule AppBackend.Repo do
  use Ecto.Repo,
    otp_app: :app_backend,
    adapter: Ecto.Adapters.Postgres
end
