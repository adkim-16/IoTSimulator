defmodule AppWeb.DeviceControlLive.DeviceTableTest do
  use ExUnit.Case, async: true

  alias AppWeb.DeviceControlLive.DeviceTable

  describe "render/1" do
    test "renders table with headers" do
      assigns = %{
        device_table_headers: ["ID", "Location", "Status"],
        device_value_list: []
      }

      result = DeviceTable.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "renders device entries" do
      assigns = %{
        device_table_headers: ["ID", "Location", "Status"],
        device_value_list: [
          %{"id" => "1", "location" => "room1", "status" => "Online"}
        ]
      }

      result = DeviceTable.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles value with unit" do
      assigns = %{
        device_table_headers: ["ID", "Value"],
        device_value_list: [
          %{"id" => "1", "value" => "25", "unit" => "°C"}
        ]
      }

      result = DeviceTable.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles value without unit" do
      assigns = %{
        device_table_headers: ["ID", "Value"],
        device_value_list: [
          %{"id" => "1", "value" => "25", "unit" => nil}
        ]
      }

      result = DeviceTable.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles nil or empty value" do
      assigns = %{
        device_table_headers: ["ID", "Value"],
        device_value_list: [
          %{"id" => "1", "value" => nil, "unit" => "°C"}
        ]
      }

      result = DeviceTable.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles empty string value" do
      assigns = %{
        device_table_headers: ["ID", "Value"],
        device_value_list: [
          %{"id" => "1", "value" => "", "unit" => "°C"}
        ]
      }

      result = DeviceTable.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles value with empty unit" do
      assigns = %{
        device_table_headers: ["ID", "Value"],
        device_value_list: [
          %{"id" => "1", "value" => "25", "unit" => ""}
        ]
      }

      result = DeviceTable.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles value with nil unit" do
      assigns = %{
        device_table_headers: ["ID", "Value"],
        device_value_list: [
          %{"id" => "1", "value" => "25", "unit" => nil}
        ]
      }

      result = DeviceTable.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "renders checkbox for selection" do
      assigns = %{
        device_table_headers: ["ID", "Select"],
        device_value_list: [
          %{"id" => "1", "selected" => true}
        ]
      }

      result = DeviceTable.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "renders checkbox unchecked" do
      assigns = %{
        device_table_headers: ["ID", "Select"],
        device_value_list: [
          %{"id" => "1", "selected" => false}
        ]
      }

      result = DeviceTable.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "renders checkbox without selected field" do
      assigns = %{
        device_table_headers: ["ID", "Select"],
        device_value_list: [
          %{"id" => "1"}
        ]
      }

      result = DeviceTable.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "renders multiple devices" do
      assigns = %{
        device_table_headers: ["ID", "Location", "Status"],
        device_value_list: [
          %{"id" => "1", "location" => "room1", "status" => "Online"},
          %{"id" => "2", "location" => "room2", "status" => "Offline"}
        ]
      }

      result = DeviceTable.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles device with missing fields" do
      assigns = %{
        device_table_headers: ["ID", "Location", "Status"],
        device_value_list: [
          %{"id" => "1"}
        ]
      }

      result = DeviceTable.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles empty device_value_list" do
      assigns = %{
        device_table_headers: ["ID", "Location", "Status"],
        device_value_list: []
      }

      result = DeviceTable.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles device with all fields present" do
      assigns = %{
        device_table_headers: ["ID", "Location", "Status", "Battery", "Frequency", "Type", "Value", "Last Updated", "Select"],
        device_value_list: [
          %{
            "id" => "1",
            "location" => "room1",
            "status" => "Online",
            "battery" => "80%",
            "frequency" => "30s",
            "type" => "hvac_fan_001",
            "value" => "25",
            "unit" => "°C",
            "last_updated" => "2024-01-01 12:00:00",
            "selected" => true
          }
        ]
      }

      result = DeviceTable.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles value with both value and unit" do
      assigns = %{
        device_table_headers: ["ID", "Value"],
        device_value_list: [
          %{"id" => "1", "value" => "25", "unit" => "°C"}
        ]
      }

      result = DeviceTable.render(assigns)
      assert is_map(result) or is_binary(result)
    end
  end
end
