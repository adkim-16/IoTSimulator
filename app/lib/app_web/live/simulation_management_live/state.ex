defmodule AppWeb.SimulationManagementLive.State do
  @moduledoc """
  Handles state initialization for SimulationManagementLive.
  """

  alias AppBackend.Simulations

  @device_models [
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

  def initialize_socket(socket) do
    simulations = Simulations.list_simulations()

    Phoenix.Component.assign(socket,
      simulations: simulations,
      device_models: @device_models,
      model_quantities: %{},
      message: nil,
      starting_simulation_id: nil,
      stopping_simulation_id: nil,
      show_add_modal: false,
      search_term: "",
      sort_by: "name",
      sort_direction: "asc",
      show_filters_modal: false
    )
  end

  def device_models, do: @device_models
end
