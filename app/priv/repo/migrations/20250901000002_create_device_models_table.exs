
defmodule AppBackend.Repo.Migrations.CreateDeviceModelsTable do
  use Ecto.Migration

  def change do
    create table(:device_models) do
      add :model_key, :string, null: false
      add :description, :string
      add :default_frequency, :integer
      add :default_fan_speed, :integer
      add :capabilities, :map
      add :inserted_at, :naive_datetime, null: false
      add :updated_at, :naive_datetime, null: false
    end

    create unique_index(:device_models, [:model_key])
  end
end
