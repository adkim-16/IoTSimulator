defmodule AppBackend.Filtering do
  @moduledoc """
  Generic filtering utilities for database queries.
  Provides common filtering patterns for text search, status filtering, and date ranges.
  """

  import Ecto.Query, warn: false

  @doc """
  Applies text search filter to a query field.

  ## Examples

      iex> apply_text_filter(query, :name, "office")
      # Returns query with ILIKE filter on name field

      iex> apply_text_filter(query, :description, "hvac")
      # Returns query with ILIKE filter on description field
  """
  def apply_text_filter(query, _field, nil), do: query
  def apply_text_filter(query, _field, ""), do: query

  def apply_text_filter(query, field, search_term) when is_binary(search_term) do
    search_pattern = "%#{search_term}%"
    where(query, [q], ilike(field(q, ^field), ^search_pattern))
  end

  @doc """
  Applies status filter to a query field.

  ## Examples

      iex> apply_status_filter(query, :status, "active")
      # Returns query with status = "active"

      iex> apply_status_filter(query, :status, "all")
      # Returns query unchanged (no filter)
  """
  def apply_status_filter(query, _field, "all"), do: query
  def apply_status_filter(query, _field, nil), do: query
  def apply_status_filter(query, _field, ""), do: query

  def apply_status_filter(query, field, status) when is_binary(status) do
    where(query, [q], field(q, ^field) == ^status)
  end

  @doc """
  Applies date range filter to a timestamp field.

  ## Examples

      iex> apply_date_range_filter(query, :inserted_at, ~D[2024-01-01], ~D[2024-12-31])
      # Returns query with date range filter
  """
  def apply_date_range_filter(query, _field, nil, nil), do: query
  def apply_date_range_filter(query, field, start_date, nil) do
    where(query, [q], field(q, ^field) >= ^start_date)
  end
  def apply_date_range_filter(query, field, nil, end_date) do
    where(query, [q], field(q, ^field) <= ^end_date)
  end
  def apply_date_range_filter(query, field, start_date, end_date) do
    where(query, [q], field(q, ^field) >= ^start_date and field(q, ^field) <= ^end_date)
  end

  @doc """
  Applies multiple filters to a query based on a filter map.

  ## Examples

      iex> apply_filters(query, %{search: "office", status: "active"})
      # Returns query with both text and status filters applied
  """
  def apply_filters(query, filters) when is_map(filters) do
    Enum.reduce(filters, query, fn {filter_type, value}, acc_query ->
      case filter_type do
        :search -> apply_text_filter(acc_query, :name, value)
        :search_description -> apply_text_filter(acc_query, :description, value)
        :status -> apply_status_filter(acc_query, :status, value)
        :date_from -> apply_date_range_filter(acc_query, :inserted_at, value, nil)
        :date_to -> apply_date_range_filter(acc_query, :inserted_at, nil, value)
        _ -> acc_query
      end
    end)
  end

  @doc """
  Applies sorting to a query.

  ## Examples

      iex> apply_sorting(query, "name", "asc")
      # Returns query ordered by name ascending

      iex> apply_sorting(query, "created_at", "desc")
      # Returns query ordered by created_at descending
  """
  def apply_sorting(query, nil, _direction), do: query
  def apply_sorting(query, "", _direction), do: query
  def apply_sorting(query, field, direction) when field in ["name", "created_at", "updated_at", "status"] do
    order_direction = if direction == "desc", do: :desc, else: :asc
    order_by(query, [q], [{^order_direction, field(q, ^String.to_atom(field))}])
  end
  def apply_sorting(query, _field, _direction), do: query

  @doc """
  Applies pagination to a query.

  ## Examples

      iex> apply_pagination(query, 1, 10)
      # Returns query with limit 10 and offset 0

      iex> apply_pagination(query, 2, 10)
      # Returns query with limit 10 and offset 10
  """
  def apply_pagination(query, page, page_size) when is_integer(page) and is_integer(page_size) and page > 0 and page_size > 0 do
    offset = (page - 1) * page_size
    query
    |> limit(^page_size)
    |> offset(^offset)
  end
  def apply_pagination(query, _page, _page_size), do: query

  @doc """
  Applies device-specific filters for device control filtering.

  ## Examples

      iex> apply_device_filters(devices, %{search_term: "fan", search_type: "contains", status_filter: "online"})
      # Returns filtered device list
  """
  def apply_device_filters(devices, %{search_term: search_term, search_type: search_type, status_filter: status_filter}) do
    devices
    |> filter_by_search_term(search_term, search_type)
    |> filter_by_status(status_filter)
  end
  def apply_device_filters(devices, %{search_term: search_term, status_filter: status_filter}) do
    # Backward compatibility - default to contains
    devices
    |> filter_by_search_term(search_term, "contains")
    |> filter_by_status(status_filter)
  end
  def apply_device_filters(devices, _filters), do: devices

  defp filter_by_search_term(devices, nil, _search_type), do: devices
  defp filter_by_search_term(devices, "", _search_type), do: devices
  defp filter_by_search_term(devices, search_term, search_type) when is_binary(search_term) do
    search_lower = String.downcase(search_term)
    Enum.filter(devices, fn device ->
      # Handle both integer and string IDs
      device_id = case Map.get(device, "id") do
        id when is_integer(id) -> Integer.to_string(id) |> String.downcase()
        id when is_binary(id) -> String.downcase(id)
        _ -> ""
      end

      device_type = Map.get(device, "type", "") |> String.downcase()
      device_location = Map.get(device, "location", "") |> String.downcase()

      # Apply search based on search type
      case search_type do
        "exact" ->
          device_id == search_lower or
          device_type == search_lower or
          device_location == search_lower

        "starts_with" ->
          String.starts_with?(device_id, search_lower) or
          String.starts_with?(device_type, search_lower) or
          String.starts_with?(device_location, search_lower)

        "ends_with" ->
          String.ends_with?(device_id, search_lower) or
          String.ends_with?(device_type, search_lower) or
          String.ends_with?(device_location, search_lower)

        "contains" ->
          String.contains?(device_id, search_lower) or
          String.contains?(device_type, search_lower) or
          String.contains?(device_location, search_lower)

        _ ->
          # Default to contains for unknown search types
          String.contains?(device_id, search_lower) or
          String.contains?(device_type, search_lower) or
          String.contains?(device_location, search_lower)
      end
    end)
  end

  defp filter_by_status(devices, "all"), do: devices
  defp filter_by_status(devices, nil), do: devices
  defp filter_by_status(devices, ""), do: devices
  defp filter_by_status(devices, status_filter) when is_binary(status_filter) do
    Enum.filter(devices, fn device ->
      device_status = Map.get(device, "status", "")
      case status_filter do
        "online" -> String.contains?(device_status, "🟢") or String.contains?(device_status, "Online")
        "offline" -> String.contains?(device_status, "🔴") or String.contains?(device_status, "Offline")
        "warning" -> String.contains?(device_status, "🟡") or String.contains?(device_status, "Warning")
        _ -> true
      end
    end)
  end
end
