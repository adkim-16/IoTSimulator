defmodule AppBackend.SimulationDeviceCountTest do
  use AppBackend.DataCase, async: true

  alias AppBackend.Simulations.Simulation

  describe "device_count/1 with various model_quantities" do
    test "calculates correct sum for multiple models" do
      simulation = %Simulation{
        model_quantities: %{
          "hvac_fan_001" => 5,
          "air_sensor_001" => 10,
          "temperature_sensor" => 3
        }
      }

      assert Simulation.device_count(simulation) == 18
    end

    test "handles single model" do
      simulation = %Simulation{
        model_quantities: %{"model1" => 7}
      }

      assert Simulation.device_count(simulation) == 7
    end

    test "returns 0 for empty map" do
      simulation = %Simulation{model_quantities: %{}}
      assert Simulation.device_count(simulation) == 0
    end

    test "returns 0 for nil model_quantities" do
      simulation = %Simulation{model_quantities: nil}
      assert Simulation.device_count(simulation) == 0
    end

    test "handles zero quantities" do
      simulation = %Simulation{
        model_quantities: %{
          "model1" => 0,
          "model2" => 0
        }
      }

      assert Simulation.device_count(simulation) == 0
    end

    test "handles mix of zero and non-zero quantities" do
      simulation = %Simulation{
        model_quantities: %{
          "model1" => 0,
          "model2" => 5,
          "model3" => 0,
          "model4" => 10
        }
      }

      assert Simulation.device_count(simulation) == 15
    end

    test "handles large quantities" do
      simulation = %Simulation{
        model_quantities: %{
          "model1" => 1000,
          "model2" => 2000,
          "model3" => 3000
        }
      }

      assert Simulation.device_count(simulation) == 6000
    end

    test "returns 0 for non-Simulation struct" do
      assert Simulation.device_count(%{}) == 0
      assert Simulation.device_count(nil) == 0
      assert Simulation.device_count("not a simulation") == 0
    end
  end

  describe "model_quantities in database operations" do
    test "stores and retrieves model_quantities correctly" do
      attrs = %{
        name: "Test Simulation",
        model_quantities: %{
          "hvac_fan_001" => 5,
          "air_sensor_001" => 10
        }
      }

      {:ok, simulation} =
        %Simulation{}
        |> Simulation.changeset(attrs)
        |> Repo.insert()

      retrieved = Repo.get(Simulation, simulation.id)

      assert retrieved.model_quantities == %{
        "hvac_fan_001" => 5,
        "air_sensor_001" => 10
      }
      assert Simulation.device_count(retrieved) == 15
    end

    test "updates model_quantities correctly" do
      simulation =
        %Simulation{}
        |> Simulation.changeset(%{
          name: "Original",
          model_quantities: %{"model1" => 5}
        })
        |> Repo.insert!()

      updated_attrs = %{
        model_quantities: %{
          "model1" => 10,
          "model2" => 5
        }
      }

      {:ok, updated} =
        simulation
        |> Simulation.changeset(updated_attrs)
        |> Repo.update()

      assert Simulation.device_count(updated) == 15
    end

    test "handles empty model_quantities in database" do
      simulation =
        %Simulation{}
        |> Simulation.changeset(%{
          name: "Empty Quantities",
          model_quantities: %{}
        })
        |> Repo.insert!()

      retrieved = Repo.get(Simulation, simulation.id)
      assert Simulation.device_count(retrieved) == 0
    end
  end
end
