defmodule AppWeb.SimulationManagementLive.SimulationOperations do
  @moduledoc """
  Handles CRUD operations for simulations.
  """

  alias AppBackend.Simulations
  alias AppBackend.Simulations.SimulationManager
  require Logger

  def create_simulation(socket, params) do
    name = params["name"]

    model_quantities = parse_model_quantities(socket.assigns.device_models, params)
    total_devices = Enum.sum(Map.values(model_quantities))

    if total_devices > 0 do
      perform_create(socket, name, model_quantities)
    else
      Phoenix.Component.assign(socket,
        message: "Please specify at least one device type with quantity > 0"
      )
    end
  end

  def delete_simulation(socket, simulation_id) do
    case Simulations.get_simulation(simulation_id) do
      nil ->
        Phoenix.Component.assign(socket, message: "Simulation not found")

      simulation ->
        SimulationManager.stop_simulation(simulation.id)

        case Simulations.delete_simulation(simulation_id) do
          {:ok, _simulation} ->
            simulations = Simulations.list_simulations()

            Phoenix.Component.assign(socket,
              simulations: simulations,
              message: "Simulation deleted!"
            )

          {:error, _} ->
            Phoenix.Component.assign(socket, message: "Failed to delete simulation")
        end
    end
  end

  defp parse_model_quantities(device_models, params) do
    device_models
    |> Enum.map(fn model ->
      quantity_str = params["model_#{model.id}"] || "0"

      case Integer.parse(quantity_str) do
        {quantity, ""} when quantity >= 0 -> {model.id, quantity}
        _ -> {model.id, 0}
      end
    end)
    |> Enum.into(%{})
    |> Enum.filter(fn {_key, value} -> value > 0 end)
    |> Enum.into(%{})
  end

  defp perform_create(socket, name, model_quantities) do
    case Simulations.create_simulation(%{
           name: name,
           model_quantities: model_quantities
         }) do
      {:ok, _simulation} ->
        simulations = Simulations.list_simulations()

        Phoenix.Component.assign(socket,
          simulations: simulations,
          new_simulation: %{name: "", device_count: 0},
          message: "Simulation created successfully!",
          show_add_modal: false
        )

      {:error, _changeset} ->
        Phoenix.Component.assign(socket, message: "Failed to create simulation")
    end
  end
end
