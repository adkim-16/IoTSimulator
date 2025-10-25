defmodule AppWeb.SimulationManagementLive.SimulationLifecycle do
  @moduledoc """
  Handles simulation lifecycle operations (start, stop, status changes).
  """

  alias AppBackend.Simulations
  alias AppBackend.Simulations.{Simulation, SimulationManager}
  alias AppBackend.MQTT.{Publisher, TopicManager}
  require Logger

  def start_simulation(socket, simulation) do
    case SimulationManager.start_simulation(simulation.id) do
      {:ok, _container_name} ->
        handle_successful_start(socket, simulation)

      {:error, output} ->
        Phoenix.Component.assign(socket,
          message: "Failed to start simulation container: #{output}",
          starting_simulation_id: nil
        )
    end
  end

  def stop_simulation(socket, simulation) do
    case SimulationManager.stop_simulation(simulation.id) do
      :ok ->
        Phoenix.Component.assign(socket, message: "Stopping simulation...")

      {:error, output} ->
        Phoenix.Component.assign(socket,
          message: "Failed to stop container: #{output}",
          stopping_simulation_id: nil
        )
    end
  end

  def handle_status_change(socket, simulation_id) do
    updated_simulations =
      Enum.map(socket.assigns.simulations, fn sim ->
        if sim.id == simulation_id do
          Simulations.get_simulation(sim.id)
        else
          sim
        end
      end)

    is_starting = socket.assigns.starting_simulation_id == simulation_id
    is_stopping = socket.assigns.stopping_simulation_id == simulation_id

    Phoenix.Component.assign(socket,
      simulations: updated_simulations,
      message: nil,
      starting_simulation_id:
        if(is_starting, do: nil, else: socket.assigns.starting_simulation_id),
      stopping_simulation_id:
        if(is_stopping, do: nil, else: socket.assigns.stopping_simulation_id)
    )
  end

  defp handle_successful_start(socket, simulation) do
    device_count = Simulation.device_count(simulation)

    Tortoise.Connection.subscribe("app_backend_subscriber", [
      {TopicManager.simulation_data_topic(simulation.id), 0},
      {TopicManager.simulation_config_status_topic(simulation.id), 1}
    ])

    case Publisher.set_device_count(simulation.id, device_count) do
      :ok ->
        Phoenix.Component.assign(socket,
          message: "Simulation started and device count sent",
          starting_simulation_id: nil
        )

      {:ok, _ref} ->
        Phoenix.Component.assign(socket,
          message: "Simulation started and device count sent",
          starting_simulation_id: nil
        )

      {:error, reason} ->
        Phoenix.Component.assign(socket,
          message: "Started container but failed to set device count: #{inspect(reason)}",
          starting_simulation_id: nil
        )
    end
  end
end
