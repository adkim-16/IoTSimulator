defmodule AppBackend.Simulations.Simulation do
  use Ecto.Schema
  import Ecto.Changeset

  schema "simulations" do
    field :name, :string
    field :model_quantities, :map, default: %{}
    field :config_json, :map

    belongs_to :user, AppBackend.Accounts.User, foreign_key: :created_by

    timestamps(inserted_at: false, updated_at: :updated_at)
  end

  def changeset(simulation, attrs) do
    simulation
    |> cast(attrs, [:name, :model_quantities, :config_json, :created_by])
    |> validate_required([:name, :created_by])
    |> validate_length(:name, min: 1, max: 255)
    |> foreign_key_constraint(:created_by)
  end

  # Calculate total device count from model_quantities
  def device_count(%__MODULE__{model_quantities: model_quantities}) when is_map(model_quantities) do
    model_quantities
    |> Map.values()
    |> Enum.sum()
  end

  def device_count(_), do: 0
end
