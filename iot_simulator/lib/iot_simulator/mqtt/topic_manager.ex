defmodule IotSimulator.MQTT.TopicManager do
  @moduledoc """
  Central module for managing MQTT topic naming with simulation isolation
  """

  @doc """
  Retrieves the simulation ID from environment variables
  """
  def simulation_id do
    System.get_env("SIMULATION_ID")
  end

  @doc """
  Topic for device data messages
  """
  def simulation_data_topic do
    "iot/devices/#{simulation_id()}"
  end

  @doc """
  Topic for simulation configuration commands
  """
  def simulation_config_topic do
    "iot/control/config/#{simulation_id()}"
  end

  @doc """
  Topic for simulation configuration status updates
  """
  def simulation_config_status_topic do
    "iot/status/config/#{simulation_id()}"
  end

  @doc """
  Topic pattern for device metadata (sent from Phoenix backend)
  """
  def device_metadata_topic_pattern do
    "simulations/#{simulation_id()}/devices/+/metadata"
  end

  @doc """
  Topic for device metadata published by IoT Simulator
  Format: simulations/{sim_id}/devices/{device_id}/metadata
  """
  def device_metadata_topic(sim_id, device_id) do
    "simulations/#{sim_id}/devices/#{device_id}/metadata"
  end

  @doc """
  Topic pattern for subscribing to control commands (simulator receives).
  """
  def device_control_topic_pattern do
    "simulations/+/devices/+/control"
  end

  @doc """
  Topic where simulator sends ACK responses back to backend.
  """
  def device_control_ack_topic(sim_id, device_id) do
    "simulations/#{sim_id}/devices/#{device_id}/control_ack"
  end
end
