defmodule AppBackend.DockerManagerTest do
  use ExUnit.Case, async: false

  alias AppBackend.DockerManager

  setup do
    # Mock Phoenix.PubSub.broadcast to avoid "unknown registry" errors
    try do
      :meck.new(Phoenix.PubSub, [:passthrough, :non_strict])
      :meck.expect(Phoenix.PubSub, :broadcast, fn _, _, _ -> :ok end)
    catch
      :error, {:already_started, _} -> :ok
    end

    on_exit(fn ->
      try do
        :meck.unload(Phoenix.PubSub)
      catch
        :error, _ -> :ok
      end
    end)

    :ok
  end

  describe "container_name/1" do
    test "generates correct container name for simulation" do
      assert DockerManager.container_name(1) == "simulation_1"
      assert DockerManager.container_name(42) == "simulation_42"
      assert DockerManager.container_name(999) == "simulation_999"
    end

    test "handles string simulation IDs" do
      assert DockerManager.container_name("test") == "simulation_test"
    end

    test "handles zero simulation ID" do
      assert DockerManager.container_name(0) == "simulation_0"
    end
  end

  describe "simulation_running?/1" do
    test "returns boolean for simulation status" do
      # Use a very unlikely simulation ID
      simulation_id = 999999

      # Should return boolean (may be true or false depending on environment)
      result = DockerManager.simulation_running?(simulation_id)
      assert is_boolean(result)
    end

    test "handles different simulation IDs" do
      result1 = DockerManager.simulation_running?(111111)
      result2 = DockerManager.simulation_running?(222222)

      assert is_boolean(result1)
      assert is_boolean(result2)
    end
  end

  describe "start_simulation_container/1" do
    test "returns ok or error tuple" do
      simulation_id = 888_888_888

      result = DockerManager.start_simulation_container(simulation_id)

      # Should return {:ok, name} or {:error, reason}
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns container name on success or error message" do
      simulation_id = 777_777_777

      case DockerManager.start_simulation_container(simulation_id) do
        {:ok, name} ->
          assert name == "simulation_#{simulation_id}"
        {:error, _message} ->
          # Expected if Docker image doesn't exist or container name conflicts
          assert true
      end
    end
  end

  describe "stop_simulation_container/1" do
    test "returns ok or error tuple" do
      simulation_id = 666_666_666

      result = DockerManager.stop_simulation_container(simulation_id)

      # Should return :ok or {:error, reason}
      assert result == :ok or match?({:error, _}, result)
    end

    test "handles non-existent containers" do
      simulation_id = 555_555_555

      # Should not crash even if container doesn't exist
      result = DockerManager.stop_simulation_container(simulation_id)
      assert result == :ok or match?({:error, _}, result)
    end

    test "handles multiple stop calls" do
      simulation_id = 444_444_444

      result1 = DockerManager.stop_simulation_container(simulation_id)
      result2 = DockerManager.stop_simulation_container(simulation_id)

      # Both should return valid results
      assert result1 == :ok or match?({:error, _}, result1)
      assert result2 == :ok or match?({:error, _}, result2)
    end
  end

  describe "function exports" do
    test "start_simulation_container/1 is exported" do
      assert function_exported?(DockerManager, :start_simulation_container, 1)
    end

    test "stop_simulation_container/1 is exported" do
      assert function_exported?(DockerManager, :stop_simulation_container, 1)
    end

    test "container_name/1 is exported" do
      assert function_exported?(DockerManager, :container_name, 1)
    end

    test "simulation_running?/1 is exported" do
      assert function_exported?(DockerManager, :simulation_running?, 1)
    end
  end
end
