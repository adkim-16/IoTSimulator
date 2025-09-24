defmodule AppBackend.Accounts.User do
  use Ecto.Schema
  import Ecto.Changeset

  schema "users" do
    field :username, :string
    field :password_hash, :string
    field :password, :string, virtual: true

    has_many :simulations, AppBackend.Simulations.Simulation, foreign_key: :created_by

    timestamps()
  end

  def changeset(user, attrs) do
    user
    |> cast(attrs, [:username, :password])
    |> validate_required([:username, :password])
    |> validate_length(:username, min: 3, max: 100)
    |> validate_length(:password, min: 3)
    |> unique_constraint(:username)
    |> hash_password()
  end

  defp hash_password(changeset) do
    case changeset do
      %Ecto.Changeset{valid?: true, changes: %{password: password}} ->
        hashed_password = :crypto.hash(:sha256, password) |> Base.encode64()
        put_change(changeset, :password_hash, hashed_password)
      _ ->
        changeset
    end
  end
end
