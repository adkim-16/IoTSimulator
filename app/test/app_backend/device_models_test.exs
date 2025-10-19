defmodule AppBackend.DeviceModelsTest do
  use AppBackend.DataCase, async: true

  alias AppBackend.Devices.DeviceModel
  alias AppBackend.Repo

  describe "DeviceModel changeset/2" do
    test "valid changeset with all attributes" do
      attrs = %{
        model_key: "hvac_fan_001",
        description: "HVAC Fan Controller",
        default_frequency: 30,
        default_fan_speed: 50,
        capabilities: %{
          "temperature_control" => true,
          "fan_speed_control" => true
        }
      }

      changeset = DeviceModel.changeset(%DeviceModel{}, attrs)

      assert changeset.valid?
      assert changeset.changes.model_key == "hvac_fan_001"
      assert changeset.changes.description == "HVAC Fan Controller"
      assert changeset.changes.default_frequency == 30
      assert changeset.changes.default_fan_speed == 50
      assert changeset.changes.capabilities == %{
        "temperature_control" => true,
        "fan_speed_control" => true
      }
    end

    test "valid changeset with only required fields" do
      attrs = %{model_key: "sensor_001"}
      changeset = DeviceModel.changeset(%DeviceModel{}, attrs)

      assert changeset.valid?
      assert changeset.changes.model_key == "sensor_001"
    end

    test "invalid changeset with missing model_key" do
      attrs = %{description: "Some device"}
      changeset = DeviceModel.changeset(%DeviceModel{}, attrs)

      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).model_key
    end

    test "invalid changeset with empty model_key" do
      attrs = %{model_key: ""}
      changeset = DeviceModel.changeset(%DeviceModel{}, attrs)

      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).model_key
    end

    test "invalid changeset with too long model_key" do
      long_key = String.duplicate("a", 101)
      attrs = %{model_key: long_key}
      changeset = DeviceModel.changeset(%DeviceModel{}, attrs)

      refute changeset.valid?
      assert "should be at most 100 character(s)" in errors_on(changeset).model_key
    end

    test "accepts nil values for optional fields" do
      attrs = %{
        model_key: "test_model",
        description: nil,
        default_frequency: nil,
        default_fan_speed: nil,
        capabilities: nil
      }

      changeset = DeviceModel.changeset(%DeviceModel{}, attrs)
      assert changeset.valid?
    end
  end

  describe "DeviceModel database operations" do
    test "can insert valid device model" do
      attrs = %{
        model_key: "test_model_001",
        description: "Test Device",
        default_frequency: 60,
        capabilities: %{"test" => true}
      }

      changeset = DeviceModel.changeset(%DeviceModel{}, attrs)
      assert {:ok, device_model} = Repo.insert(changeset)
      assert device_model.id
      assert device_model.model_key == "test_model_001"
    end

    test "enforces unique model_key constraint" do
      attrs = %{model_key: "duplicate_model"}

      # Insert first device model
      %DeviceModel{}
      |> DeviceModel.changeset(attrs)
      |> Repo.insert!()

      # Try to insert duplicate
      assert_raise Ecto.InvalidChangesetError, fn ->
        %DeviceModel{}
        |> DeviceModel.changeset(attrs)
        |> Repo.insert!()
      end
    end

    test "can query device model by model_key" do
      attrs = %{
        model_key: "queryable_model",
        description: "A model to query"
      }

      inserted =
        %DeviceModel{}
        |> DeviceModel.changeset(attrs)
        |> Repo.insert!()

      queried = Repo.get_by(DeviceModel, model_key: "queryable_model")

      assert queried.id == inserted.id
      assert queried.description == "A model to query"
    end

    test "timestamps are set automatically" do
      attrs = %{model_key: "timestamp_test"}

      device_model =
        %DeviceModel{}
        |> DeviceModel.changeset(attrs)
        |> Repo.insert!()

      assert device_model.inserted_at
      assert device_model.updated_at
    end
  end
end
