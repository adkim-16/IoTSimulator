defmodule IotSimulatorTest do
  use ExUnit.Case
  doctest IotSimulator

  test "greets the world" do
    assert IotSimulator.hello() == :world
  end
end
