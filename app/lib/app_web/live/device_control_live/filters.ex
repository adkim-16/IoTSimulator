defmodule AppWeb.DeviceControlLive.Filters do
  @moduledoc """
  Handles filtering and searching logic for devices.
  """

  alias AppWeb.DeviceControlLive.Pagination

  def clear_filters(socket) do
    all_devices = Map.values(socket.assigns.original_device_value_map)
    paginated_list = Pagination.paginate_list(all_devices, 1, socket.assigns.page_size)
    total_pages = max(1, ceil(length(all_devices) / socket.assigns.page_size))

    Phoenix.Component.assign(socket,
      search_term: "",
      search_type: "contains",
      status_filter: "all",
      all_devices: all_devices,
      device_value_list: paginated_list,
      current_page: 1,
      total_pages: total_pages,
      total_devices: length(all_devices)
    )
  end

  def apply_filters(socket, params) do
    search_term = params["search_term"] || ""
    search_type = params["search_type"] || "contains"
    status_filter = params["status_filter"] || "all"

    all_devices = Map.values(socket.assigns.original_device_value_map)
    filtered_devices = apply_filters(all_devices, search_term, search_type, status_filter)

    paginated_list = Pagination.paginate_list(filtered_devices, 1, socket.assigns.page_size)
    total_pages = max(1, ceil(length(filtered_devices) / socket.assigns.page_size))

    Phoenix.Component.assign(socket,
      search_term: search_term,
      search_type: search_type,
      status_filter: status_filter,
      all_devices: filtered_devices,
      device_value_list: paginated_list,
      current_page: 1,
      total_pages: total_pages,
      total_devices: length(filtered_devices),
      show_filters_modal: false
    )
  end

  def update_search(socket, search_term) do
    all_devices = Map.values(socket.assigns.original_device_value_map)

    filtered_devices =
      apply_filters(
        all_devices,
        search_term,
        socket.assigns.search_type,
        socket.assigns.status_filter
      )

    paginated_list = Pagination.paginate_list(filtered_devices, 1, socket.assigns.page_size)
    total_pages = max(1, ceil(length(filtered_devices) / socket.assigns.page_size))

    Phoenix.Component.assign(socket,
      search_term: search_term,
      all_devices: filtered_devices,
      device_value_list: paginated_list,
      current_page: 1,
      total_pages: total_pages,
      total_devices: length(filtered_devices)
    )
  end

  def apply_filters(devices, search_term, search_type, status_filter) do
    devices
    |> filter_by_search(search_term, search_type)
    |> filter_by_status(status_filter)
    |> Enum.sort_by(fn device ->
      case device["id"] do
        id when is_integer(id) -> id
        id when is_binary(id) -> String.to_integer(id)
        _ -> 0
      end
    end)
  end

  defp filter_by_search(devices, "", _search_type), do: devices

  defp filter_by_search(devices, search_term, search_type) do
    search_lower = String.downcase(search_term)

    Enum.filter(devices, fn device ->
      searchable_fields = [
        to_string(device["id"]),
        device["location"] || "",
        device["type"] || "",
        device["status"] || ""
      ]

      Enum.any?(searchable_fields, fn field ->
        field_lower = String.downcase(field)

        case search_type do
          "contains" -> String.contains?(field_lower, search_lower)
          "starts_with" -> String.starts_with?(field_lower, search_lower)
          "ends_with" -> String.ends_with?(field_lower, search_lower)
          _ -> String.contains?(field_lower, search_lower)
        end
      end)
    end)
  end

  defp filter_by_status(devices, "all"), do: devices

  defp filter_by_status(devices, "online") do
    Enum.filter(devices, fn device ->
      String.contains?(device["status"] || "", "Online")
    end)
  end

  defp filter_by_status(devices, "offline") do
    Enum.filter(devices, fn device ->
      String.contains?(device["status"] || "", "Offline")
    end)
  end
end
