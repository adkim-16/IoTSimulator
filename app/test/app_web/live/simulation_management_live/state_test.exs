defmodule AppWeb.SimulationManagementLive.StateTest do
  use ExUnit.Case, async: true

  alias AppWeb.SimulationManagementLive.State

  describe "initialize_socket/1" do
    test "initializes socket with default assigns" do
      socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}}}
      result = State.initialize_socket(socket)

      assert Map.has_key?(result.assigns, :simulations)
      assert Map.has_key?(result.assigns, :device_models)
      assert Map.has_key?(result.assigns, :model_quantities)
      assert Map.has_key?(result.assigns, :message)
      assert Map.has_key?(result.assigns, :starting_simulation_id)
      assert Map.has_key?(result.assigns, :stopping_simulation_id)
      assert Map.has_key?(result.assigns, :show_add_modal)
      assert Map.has_key?(result.assigns, :search_term)
      assert Map.has_key?(result.assigns, :sort_by)
      assert Map.has_key?(result.assigns, :sort_direction)
      assert Map.has_key?(result.assigns, :show_filters_modal)
    end

    test "sets correct default values" do
      socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}}}
      result = State.initialize_socket(socket)

      assert is_list(result.assigns.simulations)
      assert is_list(result.assigns.device_models)
      assert result.assigns.model_quantities == %{}
      assert result.assigns.message == nil
      assert result.assigns.starting_simulation_id == nil
      assert result.assigns.stopping_simulation_id == nil
      assert result.assigns.show_add_modal == false
      assert result.assigns.search_term == ""
      assert result.assigns.sort_by == "name"
      assert result.assigns.sort_direction == "asc"
      assert result.assigns.show_filters_modal == false
    end

    test "device_models contains expected models" do
      socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}}}
      result = State.initialize_socket(socket)

      device_models = result.assigns.device_models
      assert length(device_models) == 2

      hvac_fan = Enum.find(device_models, &(&1.id == "hvac_fan_001"))
      assert hvac_fan != nil
      assert hvac_fan.name == "HVAC Fan Controller"
      assert String.contains?(hvac_fan.description, "Temperature control")

      air_sensor = Enum.find(device_models, &(&1.id == "air_sensor_001"))
      assert air_sensor != nil
      assert air_sensor.name == "Air Quality Sensor"
      assert String.contains?(air_sensor.description, "CO2")
    end
  end

  describe "device_models/0" do
    test "returns list of device models" do
      models = State.device_models()
      assert is_list(models)
      assert length(models) == 2
    end

    test "returns models with correct structure" do
      models = State.device_models()

      Enum.each(models, fn model ->
        assert Map.has_key?(model, :id)
        assert Map.has_key?(model, :name)
        assert Map.has_key?(model, :description)
        assert is_binary(model.id)
        assert is_binary(model.name)
        assert is_binary(model.description)
      end)
    end

    test "returns hvac_fan_001 model" do
      models = State.device_models()
      hvac_fan = Enum.find(models, &(&1.id == "hvac_fan_001"))

      assert hvac_fan != nil
      assert hvac_fan.name == "HVAC Fan Controller"
    end

    test "returns air_sensor_001 model" do
      models = State.device_models()
      air_sensor = Enum.find(models, &(&1.id == "air_sensor_001"))

      assert air_sensor != nil
      assert air_sensor.name == "Air Quality Sensor"
    end
  end
end
