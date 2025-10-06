defmodule IotSimulator.MQTT.ClientSupervisor do
  @moduledoc """
  Supervisor responsible for starting/stopping MQTT publisher and subscriber clients
  """

  use Supervisor

  @doc """
  Starts the MQTT Client Supervisor
  """
  def start_link(init_arg) do
    Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @doc """
  Initializes the supervisor with publisher and subscriber clients
  """
  @impl true
  def init(_init_arg) do
    children = [
      IotSimulator.MQTT.Publisher,
      IotSimulator.MQTT.Subscriber
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
