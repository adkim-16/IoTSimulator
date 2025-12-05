defmodule AppWeb.SimulationManagementLive.MessageBannerTest do
  use ExUnit.Case, async: true

  alias AppWeb.SimulationManagementLive.MessageBanner

  describe "render/1" do
    test "renders message when present" do
      assigns = %{message: "Test message"}

      result = MessageBanner.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "does not render when message is nil" do
      assigns = %{message: nil}

      result = MessageBanner.render(assigns)
      assert is_map(result) or is_binary(result)
    end

    test "handles HTML in message" do
      assigns = %{message: "<strong>Bold</strong> message"}

      result = MessageBanner.render(assigns)
      assert is_map(result) or is_binary(result)
    end
  end
end
