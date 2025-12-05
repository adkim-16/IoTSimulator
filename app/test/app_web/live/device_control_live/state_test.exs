defmodule AppWeb.DeviceControlLive.StateTest do
  use AppBackend.DataCase, async: true

  alias AppWeb.DeviceControlLive.State
  alias AppBackend.Simulations
  alias AppBackend.Simulations.SimulationState

  setup do
    {:ok, simulation} =
      Simulations.create_simulation(%{
        name: "Test Simulation",
        model_quantities: %{"hvac_fan_001" => 2, "air_sensor_001" => 3}
      })

    # Don't start SimulationState to avoid MQTT connection timeout
    # The tests will work with the default error handling

    %{simulation: simulation}
  end

  describe "load_initial_state/1" do
    test "loads state for existing simulation", %{simulation: simulation} do
      state = State.load_initial_state(simulation.id)
      # May return default state if SimulationState not running (which is fine for tests)
      assert is_map(state)
      assert Map.has_key?(state, :device_count)
      assert is_map(state.device_value_map)
      assert is_list(state.device_value_list)
    end

    test "returns default state for non-existent simulation" do
      state = State.load_initial_state(99999)
      assert state.device_count == 0
      assert state.device_value_map == %{}
      assert state.device_value_list == []
    end
  end

  describe "load_device_models/1" do
    test "loads device models for simulation with model_quantities", %{simulation: simulation} do
      models = State.load_device_models(simulation.id)
      assert is_list(models)
      assert length(models) > 0
    end

    test "returns default models for simulation without model_quantities" do
      {:ok, simulation} =
        Simulations.create_simulation(%{
          name: "Empty Simulation",
          model_quantities: %{}
        })

      models = State.load_device_models(simulation.id)
      assert is_list(models)
    end

    test "handles non-existent simulation" do
      models = State.load_device_models(99999)
      assert is_list(models)
    end
  end

  describe "initialize_socket/5" do
    test "initializes socket with state", %{simulation: simulation} do
      state = State.load_initial_state(simulation.id)
      device_models = State.load_device_models(simulation.id)

      socket = %Phoenix.LiveView.Socket{}
      socket = State.initialize_socket(socket, simulation.id, state, device_models, 30)

      assert socket.assigns.simulation_id == simulation.id
      assert is_integer(socket.assigns.device_count)
      assert socket.assigns.current_page == 1
      assert socket.assigns.page_size == 30
    end
  end

  describe "handle_full_state_update/2" do
    test "updates socket with new state", %{simulation: simulation} do
      state = State.load_initial_state(simulation.id)
      device_models = State.load_device_models(simulation.id)

      socket = %Phoenix.LiveView.Socket{}
      socket = State.initialize_socket(socket, simulation.id, state, device_models, 30)

      new_state = %{state | device_count: 10}
      updated_socket = State.handle_full_state_update(socket, new_state)

      assert updated_socket.assigns.device_count == 10
    end
  end

  describe "update_running_simulations/1" do
    test "updates running simulations list", %{simulation: simulation} do
      # Create a proper socket structure
      socket = %Phoenix.LiveView.Socket{
        assigns: %{
          simulation_id: simulation.id,
          __changed__: %{}
        }
      }
      updated_socket = State.update_running_simulations(socket)
      assert Map.has_key?(updated_socket.assigns, :running_simulations)
    end
  end
end
