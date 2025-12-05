defmodule AppWeb.PageHTMLTest do
  use AppWeb.ConnCase, async: true

  test "renders home page redirect" do
    conn = get(build_conn(), ~p"/")
    assert redirected_to(conn) == ~p"/login"
  end
end















