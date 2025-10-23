defmodule AppBackend.Devices.Devices do
  @moduledoc """
  The Devices context for managing device data and filtering.
  """

  alias AppBackend.Filtering

  @doc """
  Filters a list of devices based on search term and status filter.

  This function supports the frontend filtering functionality in DeviceControlLive.

  ## Parameters

  - `devices` - List of device maps
  - `filters` - Map containing filter options:
    - `:search_term` - Text to search for in device ID, type, or location
    - `:search_type` - Type of search ("contains", "starts_with", "ends_with", "exact")
    - `:status_filter` - Status to filter by ("all", "online", "offline", "warning")

  ## Examples

      iex> filter_devices(devices, %{search_term: "fan", search_type: "contains", status_filter: "online"})
      # Returns devices containing "fan" in ID/type/location and with online status

      iex> filter_devices(devices, %{search_term: "1", search_type: "exact", status_filter: "all"})
      # Returns devices with exact ID match "1"
  """
  def filter_devices(devices, filters \\ %{}) do
    Filtering.apply_device_filters(devices, filters)
  end

  @doc """
  Gets device statistics for a simulation.

  ## Parameters

  - `devices` - List of device maps
  - `simulation_id` - ID of the simulation

  ## Returns

  Map containing:
  - `:total` - Total number of devices
  - `:online` - Number of online devices
  - `:offline` - Number of offline devices
  - `:warning` - Number of devices with warning status
  - `:by_type` - Map of device counts by type
  """
  def get_device_statistics(devices, _simulation_id) do
    total = length(devices)

    online = Enum.count(devices, fn device ->
      status = Map.get(device, "status", "")
      String.contains?(status, "🟢") or String.contains?(status, "Online")
    end)

    offline = Enum.count(devices, fn device ->
      status = Map.get(device, "status", "")
      String.contains?(status, "🔴") or String.contains?(status, "Offline")
    end)

    warning = Enum.count(devices, fn device ->
      status = Map.get(device, "status", "")
      String.contains?(status, "🟡") or String.contains?(status, "Warning")
    end)

    by_type = devices
    |> Enum.group_by(&Map.get(&1, "type", "unknown"))
    |> Enum.map(fn {type, devices_of_type} -> {type, length(devices_of_type)} end)
    |> Enum.into(%{})

    %{
      total: total,
      online: online,
      offline: offline,
      warning: warning,
      by_type: by_type
    }
  end

  @doc """
  Searches devices by multiple criteria.

  ## Parameters

  - `devices` - List of device maps
  - `search_criteria` - Map containing search options:
    - `:device_id` - Search by device ID
    - `:device_type` - Search by device type
    - `:location` - Search by location
    - `:status` - Search by status
    - `:value_range` - Map with :min and :max for value filtering

  ## Examples

      iex> search_devices(devices, %{device_type: "hvac_fan_001", status: "online"})
      # Returns HVAC fan devices that are online

      iex> search_devices(devices, %{value_range: %{min: 20, max: 80}})
      # Returns devices with values between 20 and 80
  """
  def search_devices(devices, search_criteria \\ %{}) do
    Enum.filter(devices, fn device ->
      matches_criteria?(device, search_criteria)
    end)
  end

  defp matches_criteria?(device, criteria) do
    Enum.all?(criteria, fn {key, value} ->
      case key do
        :device_id ->
          device_id = Map.get(device, "id", "")
          String.contains?(String.downcase(device_id), String.downcase(value))

        :device_type ->
          device_type = Map.get(device, "type", "")
          String.contains?(String.downcase(device_type), String.downcase(value))

        :location ->
          location = Map.get(device, "location", "")
          String.contains?(String.downcase(location), String.downcase(value))

        :status ->
          status = Map.get(device, "status", "")
          case value do
            "online" -> String.contains?(status, "🟢") or String.contains?(status, "Online")
            "offline" -> String.contains?(status, "🔴") or String.contains?(status, "Offline")
            "warning" -> String.contains?(status, "🟡") or String.contains?(status, "Warning")
            _ -> String.contains?(String.downcase(status), String.downcase(value))
          end

        :value_range when is_map(value) ->
          device_value = parse_device_value(Map.get(device, "value", "0"))
          min_value = Map.get(value, :min, 0)
          max_value = Map.get(value, :max, 100)
          device_value >= min_value and device_value <= max_value

        _ -> true
      end
    end)
  end

  defp parse_device_value(value) when is_number(value), do: value
  defp parse_device_value(value) when is_binary(value) do
    case Float.parse(value) do
      {float_value, _} -> float_value
      :error -> 0
    end
  end
  defp parse_device_value(_), do: 0
end
