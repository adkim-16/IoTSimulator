defmodule AppBackend.Application do
  @moduledoc """
  The main application module that starts the supervision tree
  and initializes core components like the database repository,
  telemetry, MQTT client, and web endpoint
  """

  use Application

  @doc """
  Starts the application and its supervision tree
  """
  @impl true
  def start(_type, _args) do
    children = [
      AppWeb.Telemetry,
      AppBackend.Repo,
      {DNSCluster, query: Application.get_env(:app_backend, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: AppBackend.PubSub},
      {Registry, keys: :unique, name: AppBackend.Simulations.SimulationRegistry},
      AppBackend.Simulations.SimulationSupervisor,
      AppBackend.MQTT.ClientSupervisor,
      AppWeb.Endpoint
    ]

    opts = [strategy: :one_for_one, name: AppBackend.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @doc """
  Handles configuration changes at runtime
  """
  @impl true
  def config_change(changed, _new, removed) do
    AppWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
