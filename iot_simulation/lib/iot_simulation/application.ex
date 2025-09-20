defmodule IotSimulator.Application do
  use Application

  if Mix.env() == :dev do
    Dotenvy.load()
  end

  @impl true
  def start(_type, _args) do
    num_devices = get_num_devices()

    children = [
      {Registry, keys: :unique, name: IotSimulator.DeviceRegistry},
      {IotSimulator.DeviceSupervisor, num_devices},
      IotSimulator.MQTT,
      IotSimulator.Subscriber
    ]

    opts = [strategy: :one_for_one, name: IotSimulator.Supervisor]
    Supervisor.start_link(children, opts)
  end

  defp get_num_devices do
    System.get_env("NUM_DEVICES")
    |> case do
      nil -> 0
      str -> String.to_integer(str)
    end
  end
end
