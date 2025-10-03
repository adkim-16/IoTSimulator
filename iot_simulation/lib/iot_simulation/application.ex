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
    Starts the application and its supervision tree
  """
  @impl true
  def start(_type, _args) do
    case Dotenvy.source("./.env") do
      {:ok, env_vars} ->
        Enum.each(env_vars, fn {k, v} -> System.put_env(k, v) end)

      {:error, reason} ->
        require Logger
        Logger.warn("Failed to load .env file: #{inspect(reason)}")
    end

    num_devices = get_num_devices()

    children = [
      {Registry, keys: :unique, name: IotSimulator.DeviceRegistry},
      IotSimulator.DeviceManager,
      IotSimulator.MQTT,
      IotSimulator.DataSubscriber,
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
    # Start with 0 devices, let MQTT control the count
    0
  end
end
