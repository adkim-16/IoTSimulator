defmodule AppBackend.DockerManager do
  @moduledoc """
    Manages Docker containers for IoT simulations.
  """

  @docker_socket "/var/run/docker.sock"
  @default_network "mqtt-net"

  @doc """
    Start a simulation container
  """
  def start_simulation_container(name, image \\ "iot-simulation") do
    cmd = [
      "docker", "run", "-d",
      "--name", name,
      "--network", @default_network,
      image
    ]

    System.cmd(Enum.at(cmd, 0), Enum.slice(cmd, 1..-1))
  end

  @doc """
    Stop and remove a simulation container
  """
  def stop_simulation_container(name) do
    System.cmd("docker", ["rm", "-f", name])
  end
end
