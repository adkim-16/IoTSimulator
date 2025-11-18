defmodule IotSimulator.Models.ModelConfigs do
  @moduledoc """
  Defines configurable profiles for different types of simulated IoT devices.
  Each profile contains parameters for generating sine-wave sensor data.
  """

  @profiles %{
    "default" => %{
      amplitude: 20,      # how much the signal oscillates
      frequency: 0.1,     # how quickly it oscillates (sine wave frequency)
      offset: 50,         # baseline value (center of wave)
      noise_amplitude: 2, # random "jitter" for realism
      decimals: 1,        # number of decimal places in output
      unit: "units"       # unit of measurement
    },
    "hvac_fan_001" => %{
      amplitude: 15,      # temperature variation
      frequency: 0.05,    # slower oscillation
      offset: 25,         # baseline temperature around 25°C
      noise_amplitude: 1.5,
      decimals: 1,
      unit: "°C"          # temperature unit
    },
    "air_sensor_001" => %{
      amplitude: 30,      # air quality variation
      frequency: 0.08,    # moderate oscillation
      offset: 50,         # baseline air quality
      noise_amplitude: 3,
      decimals: 0,        # whole numbers for ppm
      unit: "ppm"         # parts per million
    }
  }

  @doc """
  Returns the configuration map for the given device type.
  Defaults to the "default" profile if not found.
  """
  def get(device_type) when is_binary(device_type) do
    Map.get(@profiles, device_type, @profiles["default"])
  end

  def get(_), do: @profiles["default"]
end
