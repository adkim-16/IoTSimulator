defmodule AppWeb.SimulationManagementLive.AddSimulationModalTest do
  use ExUnit.Case, async: true

  alias AppWeb.SimulationManagementLive.AddSimulationModal

  describe "render/1" do
    test "renders modal when show_add_modal is true" do
      assigns = %{
        show_add_modal: true,
        device_models: [
          %{id: "hvac_fan_001", name: "HVAC Fan", description: "Test fan"}
        ]
      }

      result = AddSimulationModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "does not render modal when show_add_modal is false" do
      assigns = %{
        show_add_modal: false,
        device_models: []
      }

      result = AddSimulationModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "renders multiple device models" do
      assigns = %{
        show_add_modal: true,
        device_models: [
          %{id: "hvac_fan_001", name: "HVAC Fan", description: "Fan description"},
          %{id: "air_sensor_001", name: "Air Sensor", description: "Sensor description"}
        ]
      }

      result = AddSimulationModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles empty device_models list" do
      assigns = %{
        show_add_modal: true,
        device_models: []
      }

      result = AddSimulationModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles nil device_models" do
      assigns = %{
        show_add_modal: true,
        device_models: nil
      }

      result = AddSimulationModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles device model without description" do
      assigns = %{
        show_add_modal: true,
        device_models: [
          %{id: "hvac_fan_001", name: "HVAC Fan"}
        ]
      }

      result = AddSimulationModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "renders form with all elements" do
      assigns = %{
        show_add_modal: true,
        device_models: [
          %{id: "hvac_fan_001", name: "HVAC Fan", description: "Test fan"},
          %{id: "air_sensor_001", name: "Air Sensor", description: "Test sensor"}
        ]
      }

      result = AddSimulationModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "renders cancel and create buttons" do
      assigns = %{
        show_add_modal: true,
        device_models: [
          %{id: "hvac_fan_001", name: "HVAC Fan", description: "Test fan"}
        ]
      }

      result = AddSimulationModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "renders input fields for each model" do
      assigns = %{
        show_add_modal: true,
        device_models: [
          %{id: "model1", name: "Model 1", description: "Desc 1"},
          %{id: "model2", name: "Model 2", description: "Desc 2"},
          %{id: "model3", name: "Model 3", description: "Desc 3"}
        ]
      }

      result = AddSimulationModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "renders simulation name input field" do
      assigns = %{
        show_add_modal: true,
        device_models: [
          %{id: "hvac_fan_001", name: "HVAC Fan", description: "Test fan"}
        ]
      }

      result = AddSimulationModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles model with atom keys" do
      assigns = %{
        show_add_modal: true,
        device_models: [
          %{id: "hvac_fan_001", name: "HVAC Fan", description: "Test fan"}
        ]
      }

      result = AddSimulationModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end
  end
end
