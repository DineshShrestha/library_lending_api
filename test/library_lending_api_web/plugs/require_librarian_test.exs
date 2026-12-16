defmodule LibraryLendingApiWeb.Plugs.RequireLibrarianTest do
  use LibraryLendingApiWeb.ConnCase
  alias LibraryLendingApi.Accounts.User
  alias LibraryLendingApiWeb.Plugs.RequireLibrarian

  test "halts a signed-in member with 403" do
    conn = Plug.Conn.assign(build_conn(), :current_user, %User{role: "member"})
    conn = RequireLibrarian.call(conn, [])

    assert conn.halted
    assert json_response(conn, 403) == %{"errors" => %{"detail" => "Forbidden"}}
  end
end
