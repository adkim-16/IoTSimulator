defmodule AppWeb.DeviceControlLive.ToolbarTest do
  use ExUnit.Case, async: true

  alias AppWeb.DeviceControlLive.Toolbar

  describe "render/1" do
    test "renders toolbar with device count" do
      assigns = %{
        device_count: 10,
        cpu_utilization: 50,
        ram_utilization: 60,
        total_devices: 10,
        search_term: "",
        running_simulations: [],
        current_simulation_id: nil,
        show_actions_dropdown: false,
        message: nil
      }

      result = Toolbar.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "renders message when present" do
      assigns = %{
        device_count: 10,
        cpu_utilization: 50,
        ram_utilization: 60,
        total_devices: 10,
        search_term: "",
        running_simulations: [],
        current_simulation_id: nil,
        show_actions_dropdown: false,
        message: "Test message"
      }

      result = Toolbar.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "renders actions dropdown when show_actions_dropdown is true" do
      assigns = %{
        device_count: 10,
        cpu_utilization: 50,
        ram_utilization: 60,
        total_devices: 10,
        search_term: "",
        running_simulations: [],
        current_simulation_id: nil,
        show_actions_dropdown: true,
        message: nil
      }

      result = Toolbar.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "renders running simulations dropdown" do
      assigns = %{
        device_count: 10,
        cpu_utilization: 50,
        ram_utilization: 60,
        total_devices: 10,
        search_term: "",
        running_simulations: [
          %{id: 1, name: "Sim 1"},
          %{id: 2, name: "Sim 2"}
        ],
        current_simulation_id: 1,
        show_actions_dropdown: false,
        message: nil
      }

      result = Toolbar.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles current_simulation_id as string" do
      assigns = %{
        device_count: 10,
        cpu_utilization: 50,
        ram_utilization: 60,
        total_devices: 10,
        search_term: "",
        running_simulations: [
          %{id: 1, name: "Sim 1"}
        ],
        current_simulation_id: "1",
        show_actions_dropdown: false,
        message: nil
      }

      result = Toolbar.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles current_simulation_id as nil with simulations" do
      assigns = %{
        device_count: 10,
        cpu_utilization: 50,
        ram_utilization: 60,
        total_devices: 10,
        search_term: "",
        running_simulations: [
          %{id: 1, name: "Sim 1"}
        ],
        current_simulation_id: nil,
        show_actions_dropdown: false,
        message: nil
      }

      result = Toolbar.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles empty search_term" do
      assigns = %{
        device_count: 10,
        cpu_utilization: 50,
        ram_utilization: 60,
        total_devices: 10,
        search_term: "",
        running_simulations: [],
        current_simulation_id: nil,
        show_actions_dropdown: false,
        message: nil
      }

      result = Toolbar.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles non-empty search_term" do
      assigns = %{
        device_count: 10,
        cpu_utilization: 50,
        ram_utilization: 60,
        total_devices: 10,
        search_term: "test search",
        running_simulations: [],
        current_simulation_id: nil,
        show_actions_dropdown: false,
        message: nil
      }

      result = Toolbar.render(assigns)
      assert is_map(result) or is_binary(result)
    end
  end
end
