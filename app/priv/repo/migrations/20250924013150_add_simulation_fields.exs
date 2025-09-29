defmodule AppBackend.Repo.Migrations.AddSimulationFields do
  use Ecto.Migration

  def change do
    alter table(:simulations) do
      add :device_count, :integer, default: 0
      add :is_active, :boolean, default: false
    end
  end
end
