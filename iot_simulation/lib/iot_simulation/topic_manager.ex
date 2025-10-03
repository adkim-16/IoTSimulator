defmodule IotSimulator.TopicManager do
  @moduledoc """
  Central module for managing MQTT topic naming with simulation isolation.
  """

  def simulation_id do
    System.get_env("SIMULATION_ID")
  end

  def device_data_topic do
    "iot/devices/#{simulation_id()}"
  end

  def device_control_topic do
    "iot/control/device_count/#{simulation_id()}"
  end

  def device_status_topic do
    "iot/status/device_count/#{simulation_id()}"
  end
end
