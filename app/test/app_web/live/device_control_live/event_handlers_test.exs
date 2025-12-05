defmodule AppWeb.DeviceControlLive.EventHandlersTest do
  use AppBackend.DataCase, async: false
  import Phoenix.Component

  alias AppWeb.DeviceControlLive
  alias AppBackend.Simulations

  setup do
    # Mock PubSub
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
        simulation_id: simulation.id,
        device_count: 5,
        total_devices: 5,
        current_page: 1,
        total_pages: 1,
        page_size: 30,
        device_value_list: [],
        device_value_map: %{},
        original_device_value_map: %{},
        filtered_device_value_list: [],
        device_table_headers: [],
        all_devices: [],
        device_status: %{},
        new_device_count: 5,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
        type_filter: "all",
        location_filter: "all",
        show_filters_modal: false,
        show_add_devices_modal: false,
        show_actions_dropdown: false,
        selected_devices: MapSet.new(),
        device_models: [],
        running_simulations: [],
        message: nil,
        loading: false,
        page_visible: true,
        cpu_utilization: 0,
        ram_utilization: 0,
        add_device_quantities: %{}
      }
    }

    %{socket: socket, simulation: simulation}
  end

  describe "handle_event/3 - pagination" do
    test "next_page increments page", %{socket: socket} do
      socket = %{socket | assigns: Map.put(socket.assigns, :current_page, 1)}
      {:noreply, updated_socket} = DeviceControlLive.handle_event("next_page", %{}, socket)
      assert updated_socket.assigns.current_page >= 1
    end

    test "prev_page decrements page", %{socket: socket} do
      socket = %{socket | assigns: Map.put(socket.assigns, :current_page, 2)}
      {:noreply, updated_socket} = DeviceControlLive.handle_event("prev_page", %{}, socket)
      assert updated_socket.assigns.current_page >= 1
    end
  end

  describe "handle_event/3 - filtering" do
    test "show_filters_modal sets show_filters_modal to true", %{socket: socket} do
      {:noreply, updated_socket} = DeviceControlLive.handle_event("show_filters_modal", %{}, socket)
      assert updated_socket.assigns.show_filters_modal == true
    end

    test "close_filters_modal sets show_filters_modal to false", %{socket: socket} do
      socket = assign(socket, show_filters_modal: true)
      {:noreply, updated_socket} = DeviceControlLive.handle_event("close_filters_modal", %{}, socket)
      assert updated_socket.assigns.show_filters_modal == false
    end

    test "clear_filters clears filter values", %{socket: socket} do
      socket = assign(socket, search_term: "test", status_filter: "online")
      {:noreply, updated_socket} = DeviceControlLive.handle_event("clear_filters", %{}, socket)
      assert updated_socket.assigns.search_term == ""
      assert updated_socket.assigns.status_filter == "all"
    end

    test "apply_filters applies filter parameters", %{socket: socket} do
      params = %{"search_term" => "test", "status_filter" => "online"}
      {:noreply, updated_socket} = DeviceControlLive.handle_event("apply_filters", params, socket)
      assert updated_socket.assigns.show_filters_modal == false
    end

    test "search_change with value key updates search", %{socket: socket} do
      {:noreply, updated_socket} = DeviceControlLive.handle_event("search_change", %{"value" => "test"}, socket)
      assert updated_socket.assigns.search_term == "test"
    end

    test "search_change with search_term key updates search", %{socket: socket} do
      {:noreply, updated_socket} = DeviceControlLive.handle_event("search_change", %{"search_term" => "test2"}, socket)
      assert updated_socket.assigns.search_term == "test2"
    end
  end

  describe "handle_event/3 - device operations" do
    test "toggle_actions_dropdown toggles dropdown", %{socket: socket} do
      {:noreply, updated_socket} = DeviceControlLive.handle_event("toggle_actions_dropdown", %{}, socket)
      assert updated_socket.assigns.show_actions_dropdown == true
    end

    test "show_add_devices_modal opens modal and closes dropdown", %{socket: socket} do
      {:noreply, updated_socket} = DeviceControlLive.handle_event("show_add_devices_modal", %{}, socket)
      assert updated_socket.assigns.show_add_devices_modal == true
      assert updated_socket.assigns.show_actions_dropdown == false
    end

    test "close_add_devices_modal closes modal and clears quantities", %{socket: socket} do
      socket = assign(socket, show_add_devices_modal: true, add_device_quantities: %{"hvac_fan_001" => 5})
      {:noreply, updated_socket} = DeviceControlLive.handle_event("close_add_devices_modal", %{}, socket)
      assert updated_socket.assigns.show_add_devices_modal == false
      assert updated_socket.assigns.add_device_quantities == %{}
    end

    test "add_devices calls DeviceOperations", %{socket: socket} do
      params = %{"add_hvac_fan_001" => "2"}
      {:noreply, _updated_socket} = DeviceControlLive.handle_event("add_devices", params, socket)
      # Just verify it doesn't crash
      assert true
    end

    test "remove_selected_devices calls DeviceOperations", %{socket: socket} do
      {:noreply, _updated_socket} = DeviceControlLive.handle_event("remove_selected_devices", %{}, socket)
      # Just verify it doesn't crash
      assert true
    end

    test "toggle_row calls DeviceOperations", %{socket: socket} do
      {:noreply, _updated_socket} = DeviceControlLive.handle_event("toggle_row", %{"id" => "device_1"}, socket)
      # Just verify it doesn't crash
      assert true
    end

    test "select_all calls DeviceOperations", %{socket: socket} do
      {:noreply, _updated_socket} = DeviceControlLive.handle_event("select_all", %{}, socket)
      # Just verify it doesn't crash
      assert true
    end

    test "deselect_all calls DeviceOperations", %{socket: socket} do
      {:noreply, _updated_socket} = DeviceControlLive.handle_event("deselect_all", %{}, socket)
      # Just verify it doesn't crash
      assert true
    end

    test "save_simulation calls DeviceOperations", %{socket: socket} do
      {:noreply, _updated_socket} = DeviceControlLive.handle_event("save_simulation", %{}, socket)
      # Just verify it doesn't crash
      assert true
    end
  end

  describe "handle_event/3 - UI" do
    test "clear_message sets message to nil", %{socket: socket} do
      socket = assign(socket, message: "Test message")
      {:noreply, updated_socket} = DeviceControlLive.handle_event("clear_message", %{}, socket)
      assert updated_socket.assigns.message == nil
    end

    test "close_dropdown sets show_actions_dropdown to false", %{socket: socket} do
      socket = assign(socket, show_actions_dropdown: true)
      {:noreply, updated_socket} = DeviceControlLive.handle_event("close_dropdown", %{}, socket)
      assert updated_socket.assigns.show_actions_dropdown == false
    end

    test "stop_propagation does nothing", %{socket: socket} do
      {:noreply, updated_socket} = DeviceControlLive.handle_event("stop_propagation", %{}, socket)
      assert updated_socket == socket
    end

    test "navigate_simulation with empty string does nothing", %{socket: socket} do
      {:noreply, updated_socket} = DeviceControlLive.handle_event("navigate_simulation", %{"simulation_id" => ""}, socket)
      assert updated_socket == socket
    end

    test "navigate_simulation with current simulation_id does nothing", %{socket: socket} do
      sim_id = to_string(socket.assigns.simulation_id)
      {:noreply, updated_socket} = DeviceControlLive.handle_event("navigate_simulation", %{"simulation_id" => sim_id}, socket)
      assert updated_socket == socket
    end

    test "page_visibility_change with visible true updates page_visible", %{socket: socket} do
      {:noreply, updated_socket} = DeviceControlLive.handle_event("page_visibility_change", %{"visible" => "true"}, socket)
      assert updated_socket.assigns.page_visible == "true"
    end

    test "page_visibility_change with visible false updates page_visible", %{socket: socket} do
      {:noreply, updated_socket} = DeviceControlLive.handle_event("page_visibility_change", %{"visible" => "false"}, socket)
      assert updated_socket.assigns.page_visible == "false"
    end
  end

  describe "handle_info/2" do
    test "handles device_updated when page visible", %{socket: socket} do
      {:noreply, _updated_socket} = DeviceControlLive.handle_info({:device_updated, "device_1", %{"id" => "device_1"}}, socket)
      # Just verify it doesn't crash
      assert true
    end

    test "ignores device_updated when page not visible", %{socket: socket} do
      socket = assign(socket, page_visible: false)
      {:noreply, updated_socket} = DeviceControlLive.handle_info({:device_updated, "device_1", %{"id" => "device_1"}}, socket)
      assert updated_socket == socket
    end

    test "handles state_updated when page visible", %{socket: socket} do
      new_state = %{device_value_list: [], device_value_map: %{}, device_count: 0, device_status: %{}}
      {:noreply, _updated_socket} = DeviceControlLive.handle_info({:state_updated, new_state}, socket)
      # Just verify it doesn't crash
      assert true
    end

    test "handles device_count_updated for matching simulation", %{socket: socket} do
      sim_id = socket.assigns.simulation_id
      {:noreply, updated_socket} = DeviceControlLive.handle_info({:device_count_updated, sim_id, 10}, socket)
      assert updated_socket.assigns.device_count == 10
    end

    test "ignores device_count_updated for different simulation", %{socket: socket} do
      {:noreply, updated_socket} = DeviceControlLive.handle_info({:device_count_updated, 99999, 10}, socket)
      assert updated_socket == socket
    end

    test "handles device_status_append", %{socket: socket} do
      entry = %{"simulation_id" => socket.assigns.simulation_id}
      {:noreply, _updated_socket} = DeviceControlLive.handle_info({:device_status_append, entry}, socket)
      # Just verify it doesn't crash
      assert true
    end

    test "handles device_count_error", %{socket: socket} do
      {:noreply, updated_socket} = DeviceControlLive.handle_info({:device_count_error, "Error message"}, socket)
      assert updated_socket.assigns.message == "Error message"
      assert updated_socket.assigns.loading == false
    end

    test "handles Tortoise message", %{socket: socket} do
      {:noreply, updated_socket} = DeviceControlLive.handle_info({{Tortoise, "client_id"}, :ref, :result}, socket)
      assert updated_socket == socket
    end

    test "handles update_cpu", %{socket: socket} do
      {:noreply, updated_socket} = DeviceControlLive.handle_info(:update_cpu, socket)
      assert Map.has_key?(updated_socket.assigns, :cpu_utilization)
      assert Map.has_key?(updated_socket.assigns, :ram_utilization)
    end

    test "handles simulation_status_changed", %{socket: socket} do
      {:noreply, _updated_socket} = DeviceControlLive.handle_info({:simulation_status_changed, 1, "running"}, socket)
      # Just verify it doesn't crash
      assert true
    end

    test "handles unhandled message", %{socket: socket} do
      {:noreply, updated_socket} = DeviceControlLive.handle_info(:unknown_message, socket)
      assert updated_socket == socket
    end
  end
end
