defmodule AppBackend.Repo.Migrations.RemoveTimestampsFromUsers do
  use Ecto.Migration

  def change do
    alter table(:users) do
      remove :inserted_at, :naive_datetime
      remove :updated_at, :naive_datetime
    end

  end
end
