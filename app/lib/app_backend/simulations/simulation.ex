defmodule AppBackend.Simulations.Simulation do
  use Ecto.Schema
  import Ecto.Changeset

  schema "simulations" do
    field :name, :string
    field :status, :string, default: "stopped"
    field :model_quantities, :map, default: %{}
    field :config_json, :map
    field :device_count, :integer, default: 0
    field :is_active, :boolean, default: false

    belongs_to :user, AppBackend.Accounts.User, foreign_key: :created_by

    timestamps()
  end

  def changeset(simulation, attrs) do
    simulation
    |> cast(attrs, [:name, :status, :model_quantities, :config_json, :created_by, :device_count, :is_active])
    |> validate_required([:name, :created_by])
    |> validate_length(:name, min: 1, max: 255)
    |> validate_inclusion(:status, ["running", "stopped"])
    |> foreign_key_constraint(:created_by)
  end
end
