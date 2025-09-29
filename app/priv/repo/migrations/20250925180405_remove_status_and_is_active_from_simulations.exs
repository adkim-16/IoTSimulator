defmodule AppBackend.Repo.Migrations.RemoveStatusAndIsActiveFromSimulations do
  use Ecto.Migration

  def change do
    alter table(:simulations) do
      remove :status, :string
      remove :is_active, :boolean
    end

  end
end
