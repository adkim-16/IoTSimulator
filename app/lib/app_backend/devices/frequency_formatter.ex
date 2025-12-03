defmodule AppBackend.Devices.FrequencyFormatter do
  @moduledoc """
  Formats device frequency for display in the UI.
  Converts seconds to "every Xs" or "every X min" format.
  """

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

  def format_frequency(seconds) when is_integer(seconds) and seconds > 0 do
    "every #{seconds}s"
  end

  def format_frequency(seconds) when is_binary(seconds) do
    # Already formatted, return as-is
    seconds
  end

  def format_frequency(_), do: "every 30s"

  @doc """
  Parses a formatted frequency string back to seconds.
  Handles "every Xs", "every X min", "every 5 min" formats.
  """
  def parse_frequency("every " <> rest) do
    case rest do
      "5 min" -> 300
      "1 min" -> 60
      num_str ->
        case Integer.parse(num_str) do
          {num, "s"} -> num
          {num, " min"} -> num * 60
          {num, _} -> num
          :error -> 30
        end
    end
  end

  def parse_frequency(seconds) when is_integer(seconds), do: seconds
  def parse_frequency(_), do: 30
end
