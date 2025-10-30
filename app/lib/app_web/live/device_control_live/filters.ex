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
      type_filter: "all",
      location_filter: "all",
      all_devices: all_devices,
      device_value_list: paginated_list,
      current_page: 1,
      total_pages: total_pages,
      total_devices: length(all_devices)
    )
  end

  def apply_filters(socket, params) do
    # Get current values from socket assigns to preserve when form fields are empty or unchanged
    current_search_term = Map.get(socket.assigns, :search_term, "")
    current_search_type = Map.get(socket.assigns, :search_type, "contains")
    current_status_filter = Map.get(socket.assigns, :status_filter, "all")
    current_type_filter = Map.get(socket.assigns, :type_filter, "all")
    current_location_filter = Map.get(socket.assigns, :location_filter, "all")

    # Use params if provided and not empty, otherwise preserve current values
    # This allows multiple filters to work together - when you change one filter,
    # the others maintain their current values
    search_term =
      case params["search_term"] do
        nil -> current_search_term
        "" -> current_search_term
        val -> val
      end

    search_type = params["search_type"] || current_search_type
    status_filter = params["status_filter"] || current_status_filter
    type_filter = params["type_filter"] || current_type_filter
    location_filter = params["location_filter"] || current_location_filter

    all_devices = Map.values(socket.assigns.original_device_value_map)
    filtered_devices = apply_filters(all_devices, search_term, search_type, status_filter, type_filter, location_filter)

    paginated_list = Pagination.paginate_list(filtered_devices, 1, socket.assigns.page_size)
    total_pages = max(1, ceil(length(filtered_devices) / socket.assigns.page_size))

    Phoenix.Component.assign(socket,
      search_term: search_term,
      search_type: search_type,
      status_filter: status_filter,
      type_filter: type_filter,
      location_filter: location_filter,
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
        socket.assigns.status_filter,
        socket.assigns.type_filter,
        socket.assigns.location_filter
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

  def apply_filters(devices, search_term, search_type, status_filter, type_filter, location_filter) do
    devices
    |> filter_by_search(search_term, search_type)
    |> filter_by_status(status_filter)
    |> filter_by_type(type_filter)
    |> filter_by_location(location_filter)
    |> Enum.sort_by(fn device ->
      case device["id"] do
        id when is_integer(id) -> id
        id when is_binary(id) ->
          case Integer.parse(id) do
            {num, _} -> num
            :error -> 0
          end
        _ -> 0
      end
    end)
  end

  defp filter_by_search(devices, "", _search_type), do: devices

  defp filter_by_search(devices, search_term, search_type) do
    # Check if search term is a range or list of IDs
    if is_id_range_or_list?(search_term) do
      filter_by_id_range(devices, search_term)
    else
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
  end

  # Checks if search term looks like a range (e.g., "1-10") or list (e.g., "1,2,3" or "1-5,10-15")
  defp is_id_range_or_list?(term) do
    cond do
      String.contains?(term, "-") -> true
      String.contains?(term, ",") -> true
      true -> false
    end
  end

  # Parses and filters by device ID ranges or lists
  # Supports: "1-10", "1,2,3", "1-5,10-15", "1,2-5,10"
  defp filter_by_id_range(devices, range_str) do
    target_ids = parse_id_range(range_str)

    Enum.filter(devices, fn device ->
      device_id = parse_device_id(device["id"])
      device_id in target_ids
    end)
  end

  # Parses device ID into integer
  defp parse_device_id(id) when is_integer(id), do: id
  defp parse_device_id(id) when is_binary(id) do
    case Integer.parse(id) do
      {num, _} -> num
      :error -> -1
    end
  end
  defp parse_device_id(_), do: -1

  # Parses range string like "1-10", "1,2,3", "1-5,10-15" into list of integers
  defp parse_id_range(range_str) do
    range_str
    |> String.replace(" ", "")
    |> String.split(",")
    |> Enum.flat_map(fn segment ->
      if String.contains?(segment, "-") do
        case String.split(segment, "-") do
          [start_str, end_str] ->
            case {Integer.parse(start_str), Integer.parse(end_str)} do
              {{start, _}, {end_id, _}} when start <= end_id ->
                Enum.to_list(start..end_id)
              _ ->
                []
            end
          _ ->
            []
        end
      else
        case Integer.parse(segment) do
          {num, _} -> [num]
          :error -> []
        end
      end
    end)
    |> Enum.uniq()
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

  defp filter_by_type(devices, "all"), do: devices

  defp filter_by_type(devices, type_filter) do
    Enum.filter(devices, fn device ->
      device_type = String.downcase(device["type"] || "")
      filter_type = String.downcase(type_filter)
      device_type == filter_type
    end)
  end

  defp filter_by_location(devices, "all"), do: devices

  defp filter_by_location(devices, location_filter) do
    Enum.filter(devices, fn device ->
      device_location = String.downcase(device["location"] || "")
      filter_location = String.downcase(location_filter)
      device_location == filter_location
    end)
  end
end
