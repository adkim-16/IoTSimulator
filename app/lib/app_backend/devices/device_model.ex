defmodule AppBackend.Devices.DeviceModel do
  use Ecto.Schema
  import Ecto.Changeset

  schema "device_models" do
    field :model_key, :string
    field :description, :string
    field :default_frequency, :integer
    field :default_fan_speed, :integer
    field :capabilities, :map

    timestamps()
  end

  def changeset(device_model, attrs) do
    device_model
    |> cast(attrs, [
      :model_key,
      :description,
      :default_frequency,
      :default_fan_speed,
      :capabilities
    ])
    |> validate_required([:model_key])
    |> validate_length(:model_key, min: 1, max: 100)
    |> validate_number(:default_frequency, greater_than: 0)
    |> unique_constraint(:model_key)
  end
end
