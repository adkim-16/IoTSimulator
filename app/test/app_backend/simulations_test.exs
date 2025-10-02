defmodule AppBackend.SimulationsTest do
  use AppBackend.DataCase, async: true
  alias AppBackend.Simulations
  alias AppBackend.Simulations.Simulation

  describe "list_user_simulations/1" do
    test "returns empty list for user with no simulations" do
      user = insert_user()
      assert Simulations.list_user_simulations(user.id) == []
    end

    test "returns simulations for user" do
      user = insert_user()
      simulation = insert_simulation(user.id, %{name: "Test Simulation"})

      simulations = Simulations.list_user_simulations(user.id)
      assert length(simulations) == 1
      assert hd(simulations).id == simulation.id
    end

    test "does not return simulations for other users" do
      user1 = insert_user()
      user2 = insert_user()
      insert_simulation(user1.id, %{name: "User1 Simulation"})

      assert Simulations.list_user_simulations(user2.id) == []
    end
  end

  describe "get_simulation/2" do
    test "returns simulation when user owns it" do
      user = insert_user()
      simulation = insert_simulation(user.id, %{name: "Test Simulation"})

      assert Simulations.get_simulation(user.id, simulation.id) == simulation
    end

    test "returns nil when simulation does not exist" do
      user = insert_user()
      assert Simulations.get_simulation(user.id, 999) == nil
    end

    test "returns nil when user does not own simulation" do
      user1 = insert_user()
      user2 = insert_user()
      simulation = insert_simulation(user1.id, %{name: "User1 Simulation"})

      assert Simulations.get_simulation(user2.id, simulation.id) == nil
    end
  end

  describe "create_simulation/2" do
    test "creates simulation with valid attributes" do
      user = insert_user()
      attrs = %{name: "Test Simulation", model_quantities: %{"model1" => 5}}

      assert {:ok, simulation} = Simulations.create_simulation(user.id, attrs)
      assert simulation.name == "Test Simulation"
      assert simulation.created_by == user.id
    end

    test "returns error with invalid attributes" do
      user = insert_user()
      attrs = %{name: ""}

      assert {:error, changeset} = Simulations.create_simulation(user.id, attrs)
      refute changeset.valid?
    end
  end

  describe "update_simulation/3" do
    test "updates simulation with valid attributes" do
      user = insert_user()
      simulation = insert_simulation(user.id, %{name: "Original Name"})
      attrs = %{name: "Updated Name"}

      assert {:ok, updated_simulation} = Simulations.update_simulation(user.id, simulation.id, attrs)
      assert updated_simulation.name == "Updated Name"
    end

    test "returns error when simulation not found" do
      user = insert_user()
      attrs = %{name: "Updated Name"}

      assert {:error, :not_found} = Simulations.update_simulation(user.id, 999, attrs)
    end

    test "returns error when user does not own simulation" do
      user1 = insert_user()
      user2 = insert_user()
      simulation = insert_simulation(user1.id, %{name: "User1 Simulation"})
      attrs = %{name: "Updated Name"}

      assert {:error, :not_found} = Simulations.update_simulation(user2.id, simulation.id, attrs)
    end
  end

  describe "delete_simulation/2" do
    test "deletes simulation when user owns it" do
      user = insert_user()
      simulation = insert_simulation(user.id, %{name: "Test Simulation"})

      assert {:ok, deleted_simulation} = Simulations.delete_simulation(user.id, simulation.id)
      assert deleted_simulation.id == simulation.id
      assert Simulations.get_simulation(user.id, simulation.id) == nil
    end

    test "returns error when simulation not found" do
      user = insert_user()
      assert {:error, :not_found} = Simulations.delete_simulation(user.id, 999)
    end

    test "returns error when user does not own simulation" do
      user1 = insert_user()
      user2 = insert_user()
      simulation = insert_simulation(user1.id, %{name: "User1 Simulation"})

      assert {:error, :not_found} = Simulations.delete_simulation(user2.id, simulation.id)
    end
  end

  describe "Simulation changeset/2" do
    test "valid changeset with valid attributes" do
      attrs = %{name: "Test Simulation", created_by: 1}
      changeset = Simulation.changeset(%Simulation{}, attrs)

      assert changeset.valid?
      assert changeset.changes.name == "Test Simulation"
      assert changeset.changes.created_by == 1
    end

    test "invalid changeset with missing name" do
      attrs = %{created_by: 1}
      changeset = Simulation.changeset(%Simulation{}, attrs)

      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).name
    end

    test "invalid changeset with missing created_by" do
      attrs = %{name: "Test Simulation"}
      changeset = Simulation.changeset(%Simulation{}, attrs)

      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).created_by
    end
  end

  describe "device_count/1" do
    test "calculates device count from model_quantities" do
      simulation = %Simulation{
        model_quantities: %{"model1" => 5, "model2" => 3}
      }

      assert Simulation.device_count(simulation) == 8
    end

    test "returns 0 for nil model_quantities" do
      simulation = %Simulation{model_quantities: nil}

      assert Simulation.device_count(simulation) == 0
    end

    test "returns 0 for empty model_quantities" do
      simulation = %Simulation{model_quantities: %{}}

      assert Simulation.device_count(simulation) == 0
    end
  end

  defp insert_user do
    username = "testuser_#{System.unique_integer([:positive])}"
    %AppBackend.Accounts.User{}
    |> AppBackend.Accounts.User.changeset(%{username: username, password: "password123"})
    |> Repo.insert!()
  end

  defp insert_simulation(user_id, attrs) do
    %Simulation{}
    |> Simulation.changeset(Map.put(attrs, :created_by, user_id))
    |> Repo.insert!()
  end
end
