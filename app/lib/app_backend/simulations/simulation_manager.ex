defmodule AppBackend.Simulations.SimulationManager do
  @moduledoc """
  Manages Docker containers for IoT simulations
  """
  require Logger

  @default_network "mh-net"
  @image_name "iot-simulation"

  @doc """
  Generate container name from user ID or simulation ID
  """
  def container_name(simulation_id), do: "simulation_#{simulation_id}"

  @doc """
  Starts a simulation container with a unique name
  """
  def start_simulation_container(simulation_id) do
    name = container_name(simulation_id)

    # Start the GenServer first
    case AppBackend.Simulations.SimulationSupervisor.start_simulation(simulation_id) do
      {:ok, _pid} ->
        Logger.info("Started SimulationState GenServer for #{simulation_id}")
      {:error, {:already_started, _pid}} ->
        Logger.info("SimulationState GenServer already running for #{simulation_id}")
      error ->
        Logger.error("Failed to start SimulationState GenServer: #{inspect(error)}")
    end

    cmd = [
      "docker",
      "run",
      "-d",
      "--name",
      name,
      "--network",
      @default_network,
      "--env",
      "MQTT_HOST=mqtt-broker",
      "--env",
      "MQTT_PORT=1883",
      "--env",
      "SIMULATION_ID=#{simulation_id}",
      @image_name
    ]

    Logger.info("Starting container: #{Enum.join(cmd, " ")}")
    {output, status} = System.cmd(Enum.at(cmd, 0), Enum.slice(cmd, 1..-1), stderr_to_stdout: true)

    if status == 0 do
      Logger.info("Started container #{name}: #{output}")
      Phoenix.PubSub.broadcast(
        AppBackend.PubSub,
        "simulations",
        {:simulation_status_changed, simulation_id, :started}
      )
      {:ok, name}
    else
      Logger.error("Failed to start container #{name}: #{output}")
      # Clean up GenServer if container failed to start
      AppBackend.SimulationSupervisor.stop_simulation(simulation_id)
      {:error, output}
    end
  end

  @doc """
  Stops and removes a simulation container
  """
  def stop_simulation_container(simulation_id) do
    name = container_name(simulation_id)

    {output, status} = System.cmd("docker", ["rm", "-f", name], stderr_to_stdout: true)

    # Stop the GenServer
    AppBackend.Simulations.SimulationSupervisor.stop_simulation(simulation_id)

    if status == 0 do
      Logger.info("Stopped and removed container #{name}")
      Phoenix.PubSub.broadcast(
        AppBackend.PubSub,
        "simulations",
        {:simulation_status_changed, simulation_id, :stopped}
      )
      :ok
    else
      Logger.warning("Failed to stop/remove container #{name}: #{output}")
      {:error, output}
    end
  end

  @doc """
  Checks if a simulation container is currently running
  """
  def simulation_running?(simulation_id) do
    name = container_name(simulation_id)
    {output, 0} = System.cmd("docker", ["ps", "-q", "-f", "name=#{name}"], stderr_to_stdout: true)
    String.trim(output) != ""
  end
end
