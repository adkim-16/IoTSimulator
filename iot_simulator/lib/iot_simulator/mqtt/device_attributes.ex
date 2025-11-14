defmodule IotSimulator.MQTT.DeviceAttributes do
  @moduledoc """
  Provides helper functions for generating synthetic IoT device attributes,
  such as type, location, battery level, and status.
  Uses DeviceModel data (ranges) received from Phoenix backend via MQTT.
  """

  @locations [
    "Building A - Floor 1",
    "Building A - Floor 2",
    "Building A - Floor 3",
    "Building B - Lab 101",
    "Building B - Lab 102",
    "Building B - Lab 103",
    "Conference Room A",
    "Office Floor 1",
    "Office Floor 2",
    "Outdoor - Parking Lot",
    "Outdoor - Garden",
    "Outdoor - Rooftop",
    "Server Room"
  ]

  @statuses [
    "🌐 Online",
    "🔴 Offline"
  ]

  @doc """
  Generates a random location from the predefined list
  """
  def generate_location, do: Enum.random(@locations)

  @doc """
  Generates a random status
  """
  def generate_status, do: Enum.random(@statuses)

  @doc """
  Generates a random battery percentage within the given range.
  Defaults to 1..100 if no range provided.
  """
  def generate_battery(nil), do: Enum.random(1..100)
  def generate_battery(%{"min" => min, "max" => max}) when is_integer(min) and is_integer(max) do
    Enum.random(min..max)
  end
  def generate_battery(min..max) when is_integer(min) and is_integer(max) do
    Enum.random(min..max)
  end
  def generate_battery(_), do: Enum.random(1..100)

  # Fixed frequency options: 5s, 10s, 30s, 1m (60s), 5m (300s)
  @frequency_options [5, 10, 30, 60, 300]

  @doc """
  Generates a random frequency from fixed options: 5s, 10s, 30s, 1m, 5m.
  Ignores the range parameter and uses fixed options instead.
  Returns the frequency as an integer (seconds).
  """
  def generate_frequency(_), do: Enum.random(@frequency_options)

  @doc """
  Formats frequency from seconds to display string.
  Returns "every 5 min" for 300 seconds, "every 1 min" for 60 seconds, otherwise "every Xs"
  """
  def format_frequency(seconds) when seconds == 300 do
    "every 5 min"
  end
  def format_frequency(seconds) when seconds == 60 do
    "every 1 min"
  end
  def format_frequency(seconds) when is_integer(seconds) do
    "every #{seconds}s"
  end
  def format_frequency(_), do: "every 30s"
end
