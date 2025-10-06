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
end
