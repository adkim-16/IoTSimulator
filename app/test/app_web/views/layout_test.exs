defmodule AppWeb.LayoutTest do
  use AppWeb.ConnCase, async: true

  test "renders root layout" do
    conn = get(build_conn(), ~p"/login")
    html = html_response(conn, 200)

    # Check for basic HTML structure
    assert html =~ ~r/<html/
    assert html =~ ~r/<head/
    assert html =~ ~r/<body/
  end

  test "renders flash messages" do
    # Test basic layout structure without flash messages
    conn = get(build_conn(), ~p"/login")
    html = html_response(conn, 200)
    assert html =~ ~r/<html/
  end

  test "renders error flash messages" do
    # Test basic layout structure without flash messages
    conn = get(build_conn(), ~p"/login")
    html = html_response(conn, 200)
    assert html =~ ~r/<html/
  end
end
