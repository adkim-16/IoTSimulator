defmodule AppBackend.Application do
  @moduledoc """
  The main application module that starts the supervision tree
  and initializes core components like the database repository,
  telemetry, MQTT client, and web endpoint
  """

  use Application

  alias AppBackend.Repo
  alias AppBackend.MQTT.ClientSupervisor
  alias AppBackend.SystemMetrics
  alias AppWeb.{Telemetry, Endpoint}
  alias AppBackend.Simulations.{SimulationRegistry, SimulationSupervisor}

  @doc """
  Starts the application and its supervision tree
  """
  @impl true
  def start(_type, _args) do
    children = [
      Telemetry,
      Repo,
      {DNSCluster, query: Application.get_env(:app_backend, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: AppBackend.PubSub},
      {Registry, keys: :unique, name: SimulationRegistry},
      SimulationSupervisor,
      ClientSupervisor,
      SystemMetrics,
      Endpoint
    ]

    opts = [strategy: :one_for_one, name: AppBackend.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @doc """
  Handles configuration changes at runtime
  """
  @impl true
  def config_change(changed, _new, removed) do
    Endpoint.config_change(changed, removed)
    :ok
  end
end
