defmodule AppWeb.DeviceControlLive.State do
  @moduledoc """
  Handles state initialization and updates for DeviceControlLive.
  """

  alias AppBackend.Simulations
  alias AppBackend.Simulations.SimulationState
  alias AppWeb.DeviceControlLive.{Filters, Pagination}
  require Logger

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
    case Simulations.get_simulation(simulation_id) do
      nil ->
        []

      simulation ->
        simulation.model_quantities
        |> Map.keys()
        |> Enum.map(&build_device_model/1)
    end
  end

  def initialize_socket(socket, simulation_id, state, device_models, page_size) do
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
    updated_map = Map.put(socket.assigns.device_value_map, device_id, updated_device)

    updated_list =
      Enum.map(socket.assigns.device_value_list, fn device ->
        if device["id"] == device_id, do: updated_device, else: device
      end)

    Phoenix.Component.assign(socket,
      device_value_map: updated_map,
      device_value_list: updated_list
    )
  end

  def handle_full_state_update(socket, new_state) do
    filtered_devices =
      Filters.apply_filters(
        new_state.device_value_list,
        socket.assigns.search_term,
        socket.assigns.search_type,
        socket.assigns.status_filter,
        socket.assigns.type_filter,
        socket.assigns.location_filter
      )

    total_devices = length(filtered_devices)
    total_pages = max(1, ceil(total_devices / socket.assigns.page_size))
    current_page = min(socket.assigns.current_page, total_pages)

    paginated_list =
      Pagination.paginate_list(filtered_devices, current_page, socket.assigns.page_size)

    Phoenix.Component.assign(socket,
      device_value_map: new_state.device_value_map,
      device_value_list: paginated_list,
      all_devices: filtered_devices,
      original_device_value_map: new_state.device_value_map,
      device_count: new_state.device_count,
      total_pages: total_pages,
      total_devices: total_devices,
      current_page: current_page
    )
  end

  defp build_device_model(model_key) do
    case model_key do
      "hvac_fan_001" ->
        %{
          id: "hvac_fan_001",
          name: "HVAC Fan Controller",
          description: "Temperature control, fan speed control, humidity sensing"
        }

      "air_sensor_001" ->
        %{
          id: "air_sensor_001",
          name: "Air Quality Sensor",
          description: "CO2 measurement, PM2.5 measurement, temperature measurement"
        }

      _ ->
        %{id: model_key, name: model_key, description: "Device model"}
    end
  end
end
