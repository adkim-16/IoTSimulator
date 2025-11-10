defmodule IotSimulator.DeviceSupervisor do
  @moduledoc """
  Supervises all IoT device processes
  Starts a configured number of device workers
  """

  use Supervisor

  alias IotSimulator.Device

  @doc """
  Starts the DeviceSupervisor with the specified number of devices
  """
  def start_link(num_devices) when is_integer(num_devices) do
    Supervisor.start_link(__MODULE__, num_devices, name: __MODULE__)
  end
  #hello

  # Initializes the supervisor with child device processes
  @impl true
  def init(num_devices) do
    ## Create a GenServer for each device
    children =
      for id <- 1..num_devices do
        %{
          id: {:device, id},
          start: {Device, :start_link, [id]},
          restart: :permanent,
          type: :worker
        }
      end

    Supervisor.init(children, strategy: :one_for_one)
  end
end
