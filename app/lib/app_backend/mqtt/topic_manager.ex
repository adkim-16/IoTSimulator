defmodule AppBackend.MQTT.TopicManager do
  @moduledoc """
  Central module for managing MQTT topic naming with simulation isolation.
  """

  @doc """
  Topic for device data messages
  """
  def simulation_data_topic(simulation_id) do
    "iot/devices/#{simulation_id}"
  end

  @doc """
  Topic for simulation configuration commands
  """
  def simulation_config_topic(simulation_id) do
    "iot/control/config/#{simulation_id}"
  end

  @doc """
  Topic for simulation configuration status updates
  """
  def simulation_config_status_topic(simulation_id) do
    "iot/status/config/#{simulation_id}"
  end

  @doc """
  Topic for device metadata configuration (sent from Phoenix to IoT simulator)
  """
  def device_metadata_topic(simulation_id, device_id) do
    "simulations/#{simulation_id}/devices/#{device_id}/metadata"
  end

  @doc """
  Topic pattern for device metadata subscriptions
  """
  def device_metadata_topic_pattern do
    "simulations/+/devices/+/metadata"
  end

  @doc """
  Topic where backend sends control commands to a specific device.
  Format: simulations/{sim_id}/devices/{device_id}/control
  """
  def device_control_topic(simulation_id, device_id) do
    "simulations/#{simulation_id}/devices/#{device_id}/control"
  end

  @doc """
  Topic where simulator sends ACK responses back to backend.
  Format: simulations/{sim_id}/devices/{device_id}/control_ack
  """
  def device_control_ack_topic(simulation_id, device_id) do
    "simulations/#{simulation_id}/devices/#{device_id}/control_ack"
  end

  @doc """
  Topic pattern for subscribing to all device control ACK responses.
  """
  def device_control_ack_topic_pattern do
    "simulations/+/devices/+/control_ack"
  end
end
