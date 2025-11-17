defmodule AppWeb.DeviceControlLive.Pagination do
  @moduledoc """
  Handles pagination logic for device lists.
  """

  alias AppWeb.DeviceControlLive.Filters

  def next_page(socket) do
    if socket.assigns.current_page < socket.assigns.total_pages do
      new_page = socket.assigns.current_page + 1

      # Re-apply filters to get the filtered list (maintains filter consistency)
      filtered_devices =
        Filters.apply_filters(
          socket.assigns.all_devices,
          socket.assigns.search_term,
          socket.assigns.search_type,
          socket.assigns.status_filter,
          socket.assigns.type_filter,
          socket.assigns.location_filter
        )

      # Paginate from the filtered list (maintains state consistency)
      paginated_list =
        paginate_list(filtered_devices, new_page, socket.assigns.page_size)

      # Calculate new total pages based on filtered devices
      total_devices = length(filtered_devices)
      total_pages = max(1, ceil(total_devices / socket.assigns.page_size))

      # Only update page number, paginated list, and totals - preserve all other state
      Phoenix.Component.assign(socket,
        current_page: new_page,
        device_value_list: paginated_list,
        total_pages: total_pages,
        total_devices: total_devices
      )
    else
      socket
    end
  end

  def prev_page(socket) do
    if socket.assigns.current_page > 1 do
      new_page = socket.assigns.current_page - 1

      # Re-apply filters to get the filtered list (maintains filter consistency)
      filtered_devices =
        Filters.apply_filters(
          socket.assigns.all_devices,
          socket.assigns.search_term,
          socket.assigns.search_type,
          socket.assigns.status_filter,
          socket.assigns.type_filter,
          socket.assigns.location_filter
        )

      # Paginate from the filtered list (maintains state consistency)
      paginated_list =
        paginate_list(filtered_devices, new_page, socket.assigns.page_size)

      # Calculate new total pages based on filtered devices
      total_devices = length(filtered_devices)
      total_pages = max(1, ceil(total_devices / socket.assigns.page_size))

      # Only update page number, paginated list, and totals - preserve all other state
      Phoenix.Component.assign(socket,
        current_page: new_page,
        device_value_list: paginated_list,
        total_pages: total_pages,
        total_devices: total_devices
      )
    else
      socket
    end
  end

  def paginate_list(list, page, page_size) do
    offset = (page - 1) * page_size
    list |> Enum.drop(offset) |> Enum.take(page_size)
  end
end
