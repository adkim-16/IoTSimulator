defmodule AppBackend.Repo.Migrations.RemoveInsertedAt do
  use Ecto.Migration

  def change do
    alter table(:simulations) do
      remove :inserted_at, :naive_datetime
    end

  end
end
