defmodule AppWeb.DeviceControlLive.State do
  @moduledoc """
  Handles state initialization and updates for DeviceControlLive.
  """

  alias AppBackend.Simulations
  alias AppBackend.Simulations.{SimulationManager, SimulationState}
  alias AppWeb.DeviceControlLive.{Filters, Pagination}
  require Logger

  @default_device_models [
    %{
      id: "hvac_fan_001",
      name: "HVAC Fan Controller",
      description: "Temperature control, fan speed control, humidity sensing"
    },
    %{
      id: "air_sensor_001",
      name: "Air Quality Sensor",
      description: "CO2 measurement, PM2.5 measurement, temperature measurement"
    }
  ]

  @default_models_by_id Enum.into(@default_device_models, %{}, fn model -> {model.id, model} end)

  @device_table_headers [
    "DEVICE_ID",
    "LOCATION",
    "STATUS",
    "BATTERY",
    "FREQUENCY",
    "TYPE",
    "VALUE",
    "LAST UPDATED",
    "SELECT"
  ]

  def load_initial_state(simulation_id) do
    case SimulationState.get_state(simulation_id) do
      {:error, :not_found} ->
        Logger.warning("No SimulationState GenServer found for #{simulation_id}")
        %{device_count: 0, device_status: %{}, device_value_map: %{}, device_value_list: []}

      state when is_map(state) ->
        Logger.info("[DeviceControlLive] Loaded state with #{state.device_count} devices")
        state
    end
  end

  def load_device_models(simulation_id) do
    existing_models =
      case Simulations.get_simulation(simulation_id) do
        nil ->
          []

        simulation ->
          simulation.model_quantities
          |> Map.keys()
          |> Enum.filter(&Map.has_key?(@default_models_by_id, &1))
          |> Enum.map(&build_device_model/1)
          |> Enum.reject(&is_nil/1)
      end

    merge_device_models(existing_models)
  end

  def initialize_socket(socket, simulation_id, state, device_models, page_size) do
    running_simulations =
      load_running_simulations()
      |> ensure_current_simulation(simulation_id)

    total_devices = length(state.device_value_list)
    total_pages = max(1, ceil(total_devices / page_size))
    paginated_list = Enum.take(state.device_value_list, page_size)

    Phoenix.Component.assign(socket,
      simulation_id: simulation_id,
      device_count: state.device_count,
      device_status: state.device_status,
      new_device_count: state.device_count,
      loading: false,
      message: nil,
      show_actions_dropdown: false,
      show_add_devices_modal: false,
      device_models: device_models,
      running_simulations: running_simulations,
      add_device_quantities: %{},
      device_table_headers: @device_table_headers,
      device_value_map: state.device_value_map,
      device_value_list: paginated_list,
      all_devices: state.device_value_list,
      original_device_value_map: state.device_value_map,
      current_page: 1,
      total_pages: total_pages,
      page_size: page_size,
      total_devices: total_devices,
      show_filters_modal: false,
      search_term: "",
      search_type: "contains",
      status_filter: "all",
      type_filter: "all",
      location_filter: "all"
    )
  end

  def update_single_device(socket, device_id, updated_device) do
    # Update the full device map first - this is the source of truth
    updated_map = Map.put(socket.assigns.device_value_map, device_id, updated_device)

    # Update the full all_devices list to keep it in sync with the map
    updated_all_devices =
      Enum.map(socket.assigns.all_devices, fn device ->
        if device["id"] == device_id, do: updated_device, else: device
      end)

    # Apply filters to get filtered list
    filtered_devices =
      Filters.apply_filters(
        updated_all_devices,
        socket.assigns.search_term,
        socket.assigns.search_type,
        socket.assigns.status_filter,
        socket.assigns.type_filter,
        socket.assigns.location_filter
      )

    # Repaginate from the filtered list (preserving current page)
    paginated_list =
      Pagination.paginate_list(filtered_devices, socket.assigns.current_page, socket.assigns.page_size)

    # Update all state - map, all_devices, filtered list, and paginated list
    Phoenix.Component.assign(socket,
      device_value_map: updated_map,
      all_devices: updated_all_devices,
      device_value_list: paginated_list,
      original_device_value_map: updated_map
    )
  end

  def handle_full_state_update(socket, new_state) do
    # Get the full device list from new_state (before filtering)
    all_devices_list = new_state.device_value_list || []

    # Apply filters to get filtered list
    filtered_devices =
      Filters.apply_filters(
        all_devices_list,
        socket.assigns.search_term,
        socket.assigns.search_type,
        socket.assigns.status_filter,
        socket.assigns.type_filter,
        socket.assigns.location_filter
      )

    # Calculate pagination
    total_devices = length(filtered_devices)
    total_pages = max(1, ceil(total_devices / socket.assigns.page_size))
    current_page = min(socket.assigns.current_page, total_pages)

    # Paginate from filtered list
    paginated_list =
      Pagination.paginate_list(filtered_devices, current_page, socket.assigns.page_size)

    # Update all state - map, all_devices (full list before filtering), filtered list, and paginated list
    Phoenix.Component.assign(socket,
      device_value_map: new_state.device_value_map,
      all_devices: all_devices_list,  # Full list before filtering (source of truth)
      device_value_list: paginated_list,  # Paginated filtered list
      original_device_value_map: new_state.device_value_map,
      device_count: new_state.device_count,
      total_pages: total_pages,
      total_devices: total_devices,
      current_page: current_page
    )
  end

  def update_running_simulations(socket) do
    running_simulations =
      load_running_simulations()
      |> ensure_current_simulation(socket.assigns.simulation_id)

    Phoenix.Component.assign(socket, running_simulations: running_simulations)
  end

  def load_running_simulations do
    Simulations.list_simulations()
    |> Enum.filter(fn simulation ->
      SimulationManager.simulation_running?(simulation.id)
    end)
    |> Enum.map(fn simulation ->
      %{
        id: to_string(simulation.id),
        name: simulation.name || "Simulation #{simulation.id}"
      }
    end)
    |> Enum.sort_by(&String.downcase(&1.name))
  end

  defp build_device_model(model_key) do
    Map.get(@default_models_by_id, model_key, %{id: model_key, name: model_key, description: "Device model"})
  end

  defp merge_device_models(existing_models) do
    existing_ids = existing_models |> Enum.map(& &1.id) |> MapSet.new()

    defaults_to_add =
      @default_device_models
      |> Enum.reject(fn model -> MapSet.member?(existing_ids, model.id) end)

    existing_models ++ defaults_to_add
  end

  defp ensure_current_simulation(running_simulations, nil), do: running_simulations
  defp ensure_current_simulation(running_simulations, ""), do: running_simulations

  defp ensure_current_simulation(running_simulations, simulation_id) do
    simulation_id_str = to_string(simulation_id)

    if Enum.any?(running_simulations, &(&1.id == simulation_id_str)) do
      running_simulations
    else
      case Simulations.get_simulation(simulation_id) do
        nil -> running_simulations
        simulation ->
          [%{id: simulation_id_str, name: simulation.name || "Simulation #{simulation_id_str}"} | running_simulations]
          |> Enum.uniq_by(& &1.id)
          |> Enum.sort_by(&String.downcase(&1.name))
      end
    end
  end
end
