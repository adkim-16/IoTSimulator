defmodule AppWebTest do
  use ExUnit.Case, async: true

  describe "static_paths/0" do
    test "returns list of static paths" do
      paths = AppWeb.static_paths()
      assert is_list(paths)
      assert "assets" in paths
      assert "fonts" in paths
      assert "images" in paths
    end
  end

  describe "module macros" do
    test "router macro exists" do
      assert function_exported?(AppWeb, :router, 0)
    end

    test "controller macro exists" do
      assert function_exported?(AppWeb, :controller, 0)
    end

    test "html macro exists" do
      assert function_exported?(AppWeb, :html, 0)
    end

    test "live_view macro exists" do
      assert function_exported?(AppWeb, :live_view, 0)
    end

    test "live_component macro exists" do
      assert function_exported?(AppWeb, :live_component, 0)
    end

    test "channel macro exists" do
      assert function_exported?(AppWeb, :channel, 0)
    end
  end
end
