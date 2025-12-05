defmodule AppWeb.UserOnMountTest do
  use AppBackend.DataCase, async: true

  alias AppWeb.UserOnMount
  alias AppBackend.Accounts

  describe "on_mount/4" do
    test "calls on_mount with default atom" do
      socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}}}
      session = %{}

      result = UserOnMount.on_mount(:default, %{}, session, socket)
      assert {:cont, updated_socket} = result
      assert Map.has_key?(updated_socket.assigns, :current_user)
    end

    test "assigns current user from session" do
      {:ok, user} = Accounts.create_user(%{username: "testuser", password: "password123"})
      socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}}}
      session = %{"user_id" => user.id}

      {:cont, updated_socket} = UserOnMount.on_mount(:default, %{}, session, socket)
      assert Map.has_key?(updated_socket.assigns, :current_user)
    end

    test "handles empty session" do
      socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}}}
      session = %{}

      {:cont, updated_socket} = UserOnMount.on_mount(:default, %{}, session, socket)
      assert Map.has_key?(updated_socket.assigns, :current_user)
    end
  end
end
