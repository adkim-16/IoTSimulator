defmodule AppBackend.DockerManager do
  @moduledoc """
  Manages Docker containers for IoT simulations.
  """

  require Logger

  @docker_socket "/var/run/docker.sock"
  @default_network "mqtt-net"
  @image_name "iot-simulation"

  # Generate container name from user ID or simulation ID
  def container_name(simulation_id),
    do: "simulation_#{simulation_id}"

  @doc """
  Starts a simulation container with a unique name.
  """
  def start_simulation_container(simulation_id) do
    name = container_name(simulation_id)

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

      AppBackend.PubSub.broadcast(
        App.PubSub,
        "simulations",
        {:simulation_status_changed, simulation_id, :started}
      )

      {:ok, name}
    else
      Logger.error("Failed to start container #{name}: #{output}")
      {:error, output}
    end
  end

  @doc """
  Stops and removes a simulation container.
  """
  def stop_simulation_container(simulation_id) do
    name = container_name(simulation_id)
    {output, status} = System.cmd("docker", ["rm", "-f", name], stderr_to_stdout: true)

    if status == 0 do
      Logger.info("Stopped and removed container #{name}")

      AppBackend.PubSub.broadcast(
        App.PubSub,
        "simulations",
        {:simulation_status_changed, simulation_id, :stopped}
      )

      :ok
    else
      Logger.warn("Failed to stop/remove container #{name}: #{output}")
      {:error, output}
    end
  end

  @doc """
  Checks if a simulation container is currently running.
  """
  def simulation_running?(simulation_id) do
    name = container_name(simulation_id)

    {output, 0} =
      System.cmd("docker", ["ps", "-q", "-f", "name=#{name}"], stderr_to_stdout: true)

    String.trim(output) != ""
  end

  @doc """
  List all running simulation containers (for admin use).
  """
  """
  def list_running_simulations do
    {output, _status} =
      System.cmd("docker", ["ps", "--filter", "name=simulation_", "--format", "{{.Names}}"],
        stderr_to_stdout: true
      )

    output
    |> String.split("\n", trim: true)
  end
  """
end
