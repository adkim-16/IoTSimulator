defmodule AppBackend.MQTT.ClientSupervisor do
  @moduledoc """
  Supervisor responsible for starting/stopping MQTT publisher and subscriber clients.
  """

  use Supervisor

  @doc """
  Starts the ClientSupervisor and its children
  """
  def start_link(init_arg) do
    Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @doc """
  Initializes the supervisor with MQTT publisher and subscriber clients
  """
  @impl true
  def init(_init_arg) do
    children = [
      AppBackend.MQTT.Publisher,
      AppBackend.MQTT.Subscriber
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
