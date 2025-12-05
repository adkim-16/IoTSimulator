defmodule AppWeb.AuthHTMLTest do
  use AppWeb.ConnCase, async: true

  test "renders login form" do
    conn = get(build_conn(), ~p"/login")
    html = html_response(conn, 200)

    # Check for basic form elements
    assert html =~ ~r/<form/
    assert html =~ ~r/username/
    assert html =~ ~r/password/
    assert html =~ ~r/submit/
  end
end
