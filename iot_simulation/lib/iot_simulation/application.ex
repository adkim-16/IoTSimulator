defmodule IotSimulator.Application do
  @moduledoc """
    The entry point for the IoT Simulator application
    This module starts and supervises:
    - A registry for devices
    - A supervisor for dynamically spawned devices
    - The MQTT publisher
    - The MQTT subscriber
    - A monitor for system metrics
  """

  use Application

  @doc """
    Loads environment variables
  """
  if Mix.env() == :dev do
    Dotenvy.load()
  end

  @doc """
    Starts the application and its supervision tree
  """
  @impl true
  def start(_type, _args) do
    num_devices = get_num_devices()

    children = [
      {Registry, keys: :unique, name: IotSimulator.DeviceRegistry},
      IotSimulator.DeviceManager,
      IotSimulator.MQTT,
      IotSimulator.Subscriber,
      IotSimulator.ControlSubscriber
    ]

    opts = [strategy: :one_for_one, name: IotSimulator.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @doc """
    Retrieves the number of devices to simulate
    Now controlled via MQTT, so start with 0
  """
  defp get_num_devices do
    0  # Start with 0 devices, let MQTT control the count
  end
end
