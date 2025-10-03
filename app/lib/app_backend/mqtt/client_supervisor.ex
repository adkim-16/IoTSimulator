defmodule AppBackend.MQTT.ClientSupervisor do
  @moduledoc """
  Supervisor responsible for starting/stopping MQTT publisher and subscriber clients.
  """

  use Supervisor

  def start_link(init_arg) do
    Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(_init_arg) do
    children = [
      AppBackend.MQTT.Publisher,
      AppBackend.MQTT.Subscriber
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
