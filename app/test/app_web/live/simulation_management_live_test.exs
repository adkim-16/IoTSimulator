defmodule AppWeb.SimulationManagementLiveTest do
  use AppWeb.ConnCase
  import Phoenix.LiveViewTest

  describe "mount/3" do
    test "redirects to login when user is not authenticated", %{conn: conn} do
      # Test without session - should redirect to login
      result = live(conn, ~p"/simulations")
      assert {:error, {:redirect, %{to: "/login"}}} = result
    end

    test "requires authentication for protected route", %{conn: conn} do
      # Test that the route is protected
      result = live(conn, ~p"/simulations")
      assert {:error, {:redirect, %{to: "/login"}}} = result
    end
  end

  describe "route protection" do
    test "simulations route requires authentication", %{conn: conn} do
      # Test that accessing simulations without auth redirects
      result = live(conn, ~p"/simulations")
      assert {:error, {:redirect, %{to: "/login"}}} = result
    end
  end
end
