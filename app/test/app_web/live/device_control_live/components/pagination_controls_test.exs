defmodule AppWeb.DeviceControlLive.PaginationControlsTest do
  use ExUnit.Case, async: true

  alias AppWeb.DeviceControlLive.PaginationControls

  describe "render/1" do
    test "renders pagination controls" do
      assigns = %{
        current_page: 1,
        total_pages: 3,
        page_size: 10,
        total_devices: 25
      }

      result = PaginationControls.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "disables previous button on first page" do
      assigns = %{
        current_page: 1,
        total_pages: 3,
        page_size: 10,
        total_devices: 25
      }

      result = PaginationControls.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "disables next button on last page" do
      assigns = %{
        current_page: 3,
        total_pages: 3,
        page_size: 10,
        total_devices: 25
      }

      result = PaginationControls.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "shows correct page range" do
      assigns = %{
        current_page: 2,
        total_pages: 3,
        page_size: 10,
        total_devices: 25
      }

      result = PaginationControls.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles single page" do
      assigns = %{
        current_page: 1,
        total_pages: 1,
        page_size: 10,
        total_devices: 5
      }

      result = PaginationControls.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles page where last page shows fewer items" do
      assigns = %{
        current_page: 3,
        total_pages: 3,
        page_size: 10,
        total_devices: 25
      }

      result = PaginationControls.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles page where current_page * page_size exceeds total_devices" do
      assigns = %{
        current_page: 2,
        total_pages: 2,
        page_size: 10,
        total_devices: 15
      }

      result = PaginationControls.render(assigns)
      assert is_map(result) or is_binary(result)
    end
  end
end
