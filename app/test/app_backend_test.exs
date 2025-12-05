defmodule AppBackendTest do
  use ExUnit.Case, async: true

  describe "module" do
    test "AppBackend module exists and is loaded" do
      assert Code.ensure_loaded?(AppBackend)
      assert function_exported?(AppBackend, :__info__, 1)
    end
  end
end
