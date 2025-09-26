defmodule AppBackend.Repo.Migrations.RemoveDeviceCountFromTable do
  use Ecto.Migration

  def change do

    alter table(:simulations) do
      remove :device_count, :integer
    end

  end
end
