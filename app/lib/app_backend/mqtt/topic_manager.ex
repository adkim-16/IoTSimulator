defmodule AppBackend.MQTT.TopicManager do
  @moduledoc """
  Central module for managing MQTT topic naming with simulation isolation.
  """

  def device_data_topic(simulation_id), do: "iot/devices/#{simulation_id}"
  def device_control_topic(simulation_id), do: "iot/control/device_count/#{simulation_id}"
  def device_status_topic(simulation_id), do: "iot/status/device_count/#{simulation_id}"
end
