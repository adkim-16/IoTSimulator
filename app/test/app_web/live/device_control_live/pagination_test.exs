defmodule AppWeb.DeviceControlLive.PaginationTest do
  use ExUnit.Case, async: true

  alias AppWeb.DeviceControlLive.Pagination

  describe "next_page/1" do
    test "increments current page" do
      devices = Enum.map(1..100, fn i -> %{"id" => "device_#{i}"} end)
      socket = %Phoenix.LiveView.Socket{
        assigns: %{
          __changed__: %{},
          current_page: 1,
          total_pages: 4,
          page_size: 30,
          all_devices: devices,
          search_term: "",
          search_type: "",
          status_filter: "",
          type_filter: "",
          location_filter: ""
        }
      }

      updated_socket = Pagination.next_page(socket)
      assert updated_socket.assigns.current_page == 2
    end

    test "does not exceed total pages" do
      devices = Enum.map(1..30, fn i -> %{"id" => "device_#{i}"} end)
      socket = %Phoenix.LiveView.Socket{
        assigns: %{
          __changed__: %{},
          current_page: 1,
          total_pages: 1,
          page_size: 30,
          all_devices: devices,
          search_term: "",
          search_type: "",
          status_filter: "",
          type_filter: "",
          location_filter: ""
        }
      }

      updated_socket = Pagination.next_page(socket)
      assert updated_socket.assigns.current_page == 1
    end
  end

  describe "prev_page/1" do
    test "decrements current page" do
      devices = Enum.map(1..100, fn i -> %{"id" => "device_#{i}"} end)
      socket = %Phoenix.LiveView.Socket{
        assigns: %{
          __changed__: %{},
          current_page: 3,
          total_pages: 4,
          page_size: 30,
          all_devices: devices,
          search_term: "",
          search_type: "",
          status_filter: "",
          type_filter: "",
          location_filter: ""
        }
      }

      updated_socket = Pagination.prev_page(socket)
      assert updated_socket.assigns.current_page == 2
    end

    test "does not go below page 1" do
      devices = Enum.map(1..30, fn i -> %{"id" => "device_#{i}"} end)
      socket = %Phoenix.LiveView.Socket{
        assigns: %{
          __changed__: %{},
          current_page: 1,
          total_pages: 1,
          page_size: 30,
          all_devices: devices,
          search_term: "",
          search_type: "",
          status_filter: "",
          type_filter: "",
          location_filter: ""
        }
      }

      updated_socket = Pagination.prev_page(socket)
      assert updated_socket.assigns.current_page == 1
    end
  end

  describe "paginate_list/3" do
    test "paginates device list correctly" do
      devices = Enum.map(1..100, fn i -> %{"id" => "device_#{i}"} end)
      result = Pagination.paginate_list(devices, 1, 30)
      assert length(result) == 30
      assert List.first(result)["id"] == "device_1"
    end

    test "handles empty device list" do
      result = Pagination.paginate_list([], 1, 30)
      assert result == []
    end

    test "handles page beyond list length" do
      devices = Enum.map(1..30, fn i -> %{"id" => "device_#{i}"} end)
      result = Pagination.paginate_list(devices, 2, 30)
      assert result == []
    end
  end
end
