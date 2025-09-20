defmodule IotSimulator.DeviceSupervisor do
  use Supervisor

  def start_link(num_devices) when is_integer(num_devices) do
    Supervisor.start_link(__MODULE__, num_devices, name: __MODULE__)
  end

  @impl true
  def init(num_devices) do
    children =
      for id <- 1..num_devices do
        %{
          id: {:device, id},
          start: {IotSimulator.Device, :start_link, [id]},
          restart: :permanent,
          type: :worker
        }
      end

    Supervisor.init(children, strategy: :one_for_one)
  end
end
