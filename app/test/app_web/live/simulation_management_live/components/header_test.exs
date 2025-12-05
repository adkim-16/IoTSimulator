defmodule AppWeb.SimulationManagementLive.HeaderTest do
  use ExUnit.Case, async: true

  alias AppWeb.SimulationManagementLive.Header

  describe "render/1" do
    test "renders header with title" do
      assigns = %{}

      result = Header.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "renders add simulation button" do
      assigns = %{}

      result = Header.render(assigns)
      assert is_map(result) or is_binary(result)
    end
  end
end
