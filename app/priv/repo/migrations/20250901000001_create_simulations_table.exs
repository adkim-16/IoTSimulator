defmodule AppBackend.Repo.Migrations.CreateSimulationsTable do
  use Ecto.Migration

  def change do
    create table(:simulations) do
      add :name, :string, null: false
      add :model_quantities, :map, default: %{}
      add :config_json, :map
      add :created_by, references(:users, on_delete: :delete_all), null: false
      add :updated_at, :naive_datetime, null: false
    end

    create index(:simulations, [:created_by])
  end
end
