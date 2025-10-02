defmodule AppBackend.Repo.Migrations.CreateUsersTable do
  use Ecto.Migration

  def change do
    create table(:users) do
      add :username, :string, null: false
      add :password_hash, :string, null: false
    end

    create unique_index(:users, [:username])
  end
end
