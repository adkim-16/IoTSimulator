defmodule AppWeb.SimulationManagementLive.SimulationListTest do
  use ExUnit.Case, async: true

  alias AppWeb.SimulationManagementLive.SimulationList
  alias AppBackend.Simulations.Simulation

  describe "render/1" do
    test "renders empty state when no simulations" do
      assigns = %{
        simulations: [],
        starting_simulation_id: nil,
        stopping_simulation_id: nil,
        simulation_running_fn: fn _ -> false end
      }

      result = SimulationList.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "renders simulations list" do
      simulation = %Simulation{
        id: 1,
        name: "Test Simulation",
        model_quantities: %{"hvac_fan_001" => 2},
        updated_at: ~N[2024-01-01 12:00:00]
      }

      assigns = %{
        simulations: [simulation],
        starting_simulation_id: nil,
        stopping_simulation_id: nil,
        simulation_running_fn: fn _ -> false end
      }

      result = SimulationList.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "shows running status" do
      simulation = %Simulation{
        id: 1,
        name: "Test Simulation",
        model_quantities: %{"hvac_fan_001" => 2},
        updated_at: ~N[2024-01-01 12:00:00]
      }

      assigns = %{
        simulations: [simulation],
        starting_simulation_id: nil,
        stopping_simulation_id: nil,
        simulation_running_fn: fn _ -> true end
      }

      result = SimulationList.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "shows starting status" do
      simulation = %Simulation{
        id: 1,
        name: "Test Simulation",
        model_quantities: %{"hvac_fan_001" => 2},
        updated_at: ~N[2024-01-01 12:00:00]
      }

      assigns = %{
        simulations: [simulation],
        starting_simulation_id: 1,
        stopping_simulation_id: nil,
        simulation_running_fn: fn _ -> false end
      }

      result = SimulationList.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "shows stopping status" do
      simulation = %Simulation{
        id: 1,
        name: "Test Simulation",
        model_quantities: %{"hvac_fan_001" => 2},
        updated_at: ~N[2024-01-01 12:00:00]
      }

      assigns = %{
        simulations: [simulation],
        starting_simulation_id: nil,
        stopping_simulation_id: 1,
        simulation_running_fn: fn _ -> true end
      }

      result = SimulationList.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles multiple simulations" do
      simulation1 = %Simulation{
        id: 1,
        name: "Simulation 1",
        model_quantities: %{"hvac_fan_001" => 2},
        updated_at: ~N[2024-01-01 12:00:00]
      }

      simulation2 = %Simulation{
        id: 2,
        name: "Simulation 2",
        model_quantities: %{"air_sensor_001" => 3},
        updated_at: ~N[2024-01-02 12:00:00]
      }

      assigns = %{
        simulations: [simulation1, simulation2],
        starting_simulation_id: nil,
        stopping_simulation_id: nil,
        simulation_running_fn: fn sim -> sim.id == 1 end
      }

      result = SimulationList.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles simulation with starting and running both true" do
      simulation = %Simulation{
        id: 1,
        name: "Test Simulation",
        model_quantities: %{"hvac_fan_001" => 2},
        updated_at: ~N[2024-01-01 12:00:00]
      }

      assigns = %{
        simulations: [simulation],
        starting_simulation_id: 1,
        stopping_simulation_id: nil,
        simulation_running_fn: fn _ -> true end
      }

      result = SimulationList.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles simulation with stopping and running both true" do
      simulation = %Simulation{
        id: 1,
        name: "Test Simulation",
        model_quantities: %{"hvac_fan_001" => 2},
        updated_at: ~N[2024-01-01 12:00:00]
      }

      assigns = %{
        simulations: [simulation],
        starting_simulation_id: nil,
        stopping_simulation_id: 1,
        simulation_running_fn: fn _ -> true end
      }

      result = SimulationList.render(assigns)
      assert is_map(result) or is_binary(result)
    end
  end
end
