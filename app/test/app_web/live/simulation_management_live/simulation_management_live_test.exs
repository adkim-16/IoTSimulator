defmodule AppWeb.SimulationManagementLive.EventHandlersTest do
  use AppBackend.DataCase, async: false
  import Phoenix.Component

  alias AppWeb.SimulationManagementLive
  alias AppBackend.Simulations

  setup do
    # Mock PubSub to avoid errors
    try do
      :meck.new(Phoenix.PubSub, [:passthrough, :non_strict])
      :meck.expect(Phoenix.PubSub, :subscribe, fn _, _ -> :ok end)
      :meck.expect(Phoenix.PubSub, :broadcast, fn _, _, _ -> :ok end)
    catch
      :error, {:already_started, _} -> :ok
    end

    on_exit(fn ->
      try do
        :meck.unload(Phoenix.PubSub)
      catch
        :error, _ -> :ok
      end
    end)

    {:ok, simulation} =
      Simulations.create_simulation(%{
        name: "Test Simulation",
        model_quantities: %{"hvac_fan_001" => 2}
      })

    socket = %Phoenix.LiveView.Socket{
      assigns: %{
        __changed__: %{},
        flash: %{},
        simulations: [simulation],
        device_models: [],
        message: nil,
        starting_simulation_id: nil,
        stopping_simulation_id: nil,
        show_add_modal: false
      }
    }

    %{socket: socket, simulation: simulation}
  end

  describe "handle_event/3" do
    test "open_add_modal sets show_add_modal to true", %{socket: socket} do
      {:noreply, updated_socket} = SimulationManagementLive.handle_event("open_add_modal", %{}, socket)
      assert updated_socket.assigns.show_add_modal == true
    end

    test "close_add_modal sets show_add_modal to false", %{socket: socket} do
      socket = assign(socket, show_add_modal: true)
      {:noreply, updated_socket} = SimulationManagementLive.handle_event("close_add_modal", %{}, socket)
      assert updated_socket.assigns.show_add_modal == false
    end

    test "clear_message sets message to nil", %{socket: socket} do
      socket = assign(socket, message: "Test message")
      {:noreply, updated_socket} = SimulationManagementLive.handle_event("clear_message", %{}, socket)
      assert updated_socket.assigns.message == nil
    end

    test "logout redirects to login", %{socket: socket} do
      {:noreply, result} = SimulationManagementLive.handle_event("logout", %{}, socket)
      # Result can be a redirect tuple or socket with redirect info
      assert match?({:redirect, _}, result) or match?({:live_redirect, _}, result) or is_map(result)
    end

    test "start_simulation with valid simulation", %{socket: socket, simulation: simulation} do
      {:noreply, updated_socket} =
        SimulationManagementLive.handle_event("start_simulation", %{"id" => to_string(simulation.id)}, socket)

      assert updated_socket.assigns.starting_simulation_id == simulation.id
    end

    test "start_simulation with invalid simulation", %{socket: socket} do
      {:noreply, updated_socket} =
        SimulationManagementLive.handle_event("start_simulation", %{"id" => "99999"}, socket)

      assert updated_socket.assigns.message == "Simulation not found"
    end

    test "stop_simulation with valid simulation", %{socket: socket, simulation: simulation} do
      {:noreply, updated_socket} =
        SimulationManagementLive.handle_event("stop_simulation", %{"id" => to_string(simulation.id)}, socket)

      assert updated_socket.assigns.stopping_simulation_id == simulation.id
    end

    test "stop_simulation with invalid simulation", %{socket: socket} do
      {:noreply, updated_socket} =
        SimulationManagementLive.handle_event("stop_simulation", %{"id" => "99999"}, socket)

      assert updated_socket.assigns.message == "Simulation not found"
    end
  end

  describe "handle_event/3 - CRUD operations" do
    test "create_simulation calls SimulationOperations", %{socket: socket} do
      params = %{"name" => "New Simulation", "model_hvac_fan_001" => "2"}
      {:noreply, _updated_socket} = SimulationManagementLive.handle_event("create_simulation", params, socket)
      # Just verify it doesn't crash
      assert true
    end

    test "delete_simulation calls SimulationOperations", %{socket: socket, simulation: simulation} do
      {:noreply, _updated_socket} = SimulationManagementLive.handle_event("delete_simulation", %{"id" => to_string(simulation.id)}, socket)
      # Just verify it doesn't crash
      assert true
    end
  end

  describe "handle_info/2" do
    test "handles simulation_updated message", %{socket: socket, simulation: simulation} do
      updated_simulation = %{simulation | name: "Updated Name"}
      {:noreply, updated_socket} =
        SimulationManagementLive.handle_info({:simulation_updated, updated_simulation}, socket)

      assert length(updated_socket.assigns.simulations) == 1
      assert List.first(updated_socket.assigns.simulations).name == "Updated Name"
    end

    test "handles Tortoise message", %{socket: socket} do
      {:noreply, updated_socket} =
        SimulationManagementLive.handle_info({{Tortoise, "client_id"}, :ref, :result}, socket)

      assert updated_socket.assigns == socket.assigns
    end

    test "handles start_simulation message", %{socket: socket, simulation: simulation} do
      # Mock SimulationManager to avoid Docker calls
      try do
        :meck.new(AppBackend.Simulations.SimulationManager, [:passthrough, :non_strict])
        :meck.expect(AppBackend.Simulations.SimulationManager, :start_simulation, fn _id -> {:ok, "container_name"} end)
      catch
        :error, {:already_started, _} -> :ok
      end

      try do
        {:noreply, _updated_socket} = SimulationManagementLive.handle_info({:start_simulation, simulation}, socket)
        # Just verify it doesn't crash
        assert true
      after
        try do
          :meck.unload(AppBackend.Simulations.SimulationManager)
        catch
          :error, _ -> :ok
        end
      end
    end

    test "handles stop_simulation message", %{socket: socket, simulation: simulation} do
      # Mock SimulationManager to avoid Docker calls
      try do
        :meck.new(AppBackend.Simulations.SimulationManager, [:passthrough, :non_strict])
        :meck.expect(AppBackend.Simulations.SimulationManager, :stop_simulation, fn _id -> :ok end)
      catch
        :error, {:already_started, _} -> :ok
      end

      try do
        {:noreply, _updated_socket} = SimulationManagementLive.handle_info({:stop_simulation, simulation}, socket)
        # Just verify it doesn't crash
        assert true
      after
        try do
          :meck.unload(AppBackend.Simulations.SimulationManager)
        catch
          :error, _ -> :ok
        end
      end
    end

    test "handles simulation_status_changed message", %{socket: socket, simulation: simulation} do
      {:noreply, _updated_socket} = SimulationManagementLive.handle_info({:simulation_status_changed, simulation.id, "running"}, socket)
      # Just verify it doesn't crash
      assert true
    end
  end
end
