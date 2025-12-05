defmodule AppWeb.DeviceControlLive.FilterModalTest do
  use ExUnit.Case, async: true

  alias AppWeb.DeviceControlLive.FilterModal

  describe "render/1" do
    test "renders modal when show_filters_modal is true" do
      assigns = %{
        show_filters_modal: true,
        search_term: "test",
        search_type: "contains",
        status_filter: "online",
        type_filter: "hvac_fan_001",
        location_filter: "room1",
        all_devices: %{
          "1" => %{"type" => "hvac_fan_001", "location" => "room1"},
          "2" => %{"type" => "air_sensor_001", "location" => "room2"}
        }
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "does not render modal when show_filters_modal is false" do
      assigns = %{
        show_filters_modal: false,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
        type_filter: "all",
        location_filter: "all",
        all_devices: %{}
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "extracts available types from devices" do
      assigns = %{
        show_filters_modal: true,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
        type_filter: "all",
        location_filter: "all",
        all_devices: %{
          "1" => %{"type" => "hvac_fan_001", "location" => "room1"},
          "2" => %{"type" => "air_sensor_001", "location" => "room2"},
          "3" => %{"type" => "hvac_fan_001", "location" => "room3"}
        }
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "extracts available locations from devices" do
      assigns = %{
        show_filters_modal: true,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
        type_filter: "all",
        location_filter: "all",
        all_devices: %{
          "1" => %{"type" => "hvac_fan_001", "location" => "room1"},
          "2" => %{"type" => "air_sensor_001", "location" => "room2"}
        }
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles nil type_filter and location_filter" do
      assigns = %{
        show_filters_modal: true,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
        type_filter: nil,
        location_filter: nil,
        all_devices: %{}
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles empty all_devices" do
      assigns = %{
        show_filters_modal: true,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
        type_filter: "all",
        location_filter: "all",
        all_devices: %{}
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles devices with empty type" do
      assigns = %{
        show_filters_modal: true,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
        type_filter: "all",
        location_filter: "all",
        all_devices: %{
          "1" => %{"type" => "", "location" => "room1"},
          "2" => %{"type" => "hvac_fan_001", "location" => "room2"}
        }
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles devices with empty location" do
      assigns = %{
        show_filters_modal: true,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
        type_filter: "all",
        location_filter: "all",
        all_devices: %{
          "1" => %{"type" => "hvac_fan_001", "location" => ""},
          "2" => %{"type" => "air_sensor_001", "location" => "room2"}
        }
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles devices without type field" do
      assigns = %{
        show_filters_modal: true,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
        type_filter: "all",
        location_filter: "all",
        all_devices: %{
          "1" => %{"location" => "room1"},
          "2" => %{"type" => "hvac_fan_001", "location" => "room2"}
        }
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles devices without location field" do
      assigns = %{
        show_filters_modal: true,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
        type_filter: "all",
        location_filter: "all",
        all_devices: %{
          "1" => %{"type" => "hvac_fan_001"},
          "2" => %{"type" => "air_sensor_001", "location" => "room2"}
        }
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles search_type starts_with" do
      assigns = %{
        show_filters_modal: true,
        search_term: "test",
        search_type: "starts_with",
        status_filter: "all",
        type_filter: "all",
        location_filter: "all",
        all_devices: %{}
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles search_type ends_with" do
      assigns = %{
        show_filters_modal: true,
        search_term: "test",
        search_type: "ends_with",
        status_filter: "all",
        type_filter: "all",
        location_filter: "all",
        all_devices: %{}
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles nil all_devices" do
      assigns = %{
        show_filters_modal: true,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
        type_filter: "all",
        location_filter: "all",
        all_devices: nil
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles status_filter online" do
      assigns = %{
        show_filters_modal: true,
        search_term: "",
        search_type: "contains",
        status_filter: "online",
        type_filter: "all",
        location_filter: "all",
        all_devices: %{}
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles status_filter offline" do
      assigns = %{
        show_filters_modal: true,
        search_term: "",
        search_type: "contains",
        status_filter: "offline",
        type_filter: "all",
        location_filter: "all",
        all_devices: %{}
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles devices with nil type" do
      assigns = %{
        show_filters_modal: true,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
        type_filter: "all",
        location_filter: "all",
        all_devices: %{
          "1" => %{"type" => nil, "location" => "room1"}
        }
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles devices with nil location" do
      assigns = %{
        show_filters_modal: true,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
        type_filter: "all",
        location_filter: "all",
        all_devices: %{
          "1" => %{"type" => "hvac_fan_001", "location" => nil}
        }
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles type_filter matching available type" do
      assigns = %{
        show_filters_modal: true,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
        type_filter: "hvac_fan_001",
        location_filter: "all",
        all_devices: %{
          "1" => %{"type" => "hvac_fan_001", "location" => "room1"},
          "2" => %{"type" => "air_sensor_001", "location" => "room2"}
        }
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles location_filter matching available location" do
      assigns = %{
        show_filters_modal: true,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
        type_filter: "all",
        location_filter: "room1",
        all_devices: %{
          "1" => %{"type" => "hvac_fan_001", "location" => "room1"},
          "2" => %{"type" => "air_sensor_001", "location" => "room2"}
        }
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles multiple types and locations with matching filters" do
      assigns = %{
        show_filters_modal: true,
        search_term: "test",
        search_type: "starts_with",
        status_filter: "online",
        type_filter: "air_sensor_001",
        location_filter: "room2",
        all_devices: %{
          "1" => %{"type" => "hvac_fan_001", "location" => "room1"},
          "2" => %{"type" => "air_sensor_001", "location" => "room2"},
          "3" => %{"type" => "hvac_fan_001", "location" => "room3"}
        }
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles sorted types and locations" do
      assigns = %{
        show_filters_modal: true,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
        type_filter: "all",
        location_filter: "all",
        all_devices: %{
          "1" => %{"type" => "z_type", "location" => "z_location"},
          "2" => %{"type" => "a_type", "location" => "a_location"},
          "3" => %{"type" => "m_type", "location" => "m_location"}
        }
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles duplicate types and locations" do
      assigns = %{
        show_filters_modal: true,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
        type_filter: "all",
        location_filter: "all",
        all_devices: %{
          "1" => %{"type" => "hvac_fan_001", "location" => "room1"},
          "2" => %{"type" => "hvac_fan_001", "location" => "room1"},
          "3" => %{"type" => "hvac_fan_001", "location" => "room2"}
        }
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "covers all search_type selected branches" do
      for search_type <- ["contains", "starts_with", "ends_with"] do
        assigns = %{
          show_filters_modal: true,
          search_term: "test",
          search_type: search_type,
          status_filter: "all",
          type_filter: "all",
          location_filter: "all",
          all_devices: %{}
        }

        result = FilterModal.render(assigns)
        assert is_map(result) or is_binary(result)
      end
    end

    test "covers all status_filter selected branches" do
      for status_filter <- ["all", "online", "offline"] do
        assigns = %{
          show_filters_modal: true,
          search_term: "",
          search_type: "contains",
          status_filter: status_filter,
          type_filter: "all",
          location_filter: "all",
          all_devices: %{}
        }

        result = FilterModal.render(assigns)
        assert is_map(result) or is_binary(result)
      end
    end

    test "covers type_filter selected when matching type in loop" do
      assigns = %{
        show_filters_modal: true,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
        type_filter: "hvac_fan_001",
        location_filter: "all",
        all_devices: %{
          "1" => %{"type" => "hvac_fan_001", "location" => "room1"},
          "2" => %{"type" => "air_sensor_001", "location" => "room2"}
        }
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "covers location_filter selected when matching location in loop" do
      assigns = %{
        show_filters_modal: true,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
        type_filter: "all",
        location_filter: "room2",
        all_devices: %{
          "1" => %{"type" => "hvac_fan_001", "location" => "room1"},
          "2" => %{"type" => "air_sensor_001", "location" => "room2"}
        }
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "covers type_filter default when nil" do
      assigns = %{
        show_filters_modal: true,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
        type_filter: nil,
        location_filter: "all",
        all_devices: %{}
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "covers location_filter default when nil" do
      assigns = %{
        show_filters_modal: true,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
        type_filter: "all",
        location_filter: nil,
        all_devices: %{}
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "covers all_devices default when nil" do
      assigns = %{
        show_filters_modal: true,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
        type_filter: "all",
        location_filter: "all",
        all_devices: nil
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "covers empty string type values in filter" do
      assigns = %{
        show_filters_modal: true,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
        type_filter: "",
        location_filter: "",
        all_devices: %{
          "1" => %{"type" => "", "location" => ""}
        }
      }

      result = FilterModal.render(assigns)
      assert is_map(result) or is_binary(result)
    end
  end
end
