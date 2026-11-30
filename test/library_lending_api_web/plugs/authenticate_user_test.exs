defmodule LibraryLendingApiWeb.Plugs.AuthenticateUserTest do
  use LibraryLendingApiWeb.ConnCase

  alias LibraryLendingApi.Accounts
  alias LibraryLendingApiWeb.Plugs.AuthenticateUser

  test "assigns the current user for a valid bearer token", %{conn: conn} do
    assert {:ok, user} =
             Accounts.register_user(%{
               name: "Dinesh",
               email: "dinesh@example.com",
               password: "password123"
             })

    encoded_token =
      user
      |> Accounts.generate_user_session_token()
      |> Base.url_encode64(padding: false)

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{encoded_token}")
      |> AuthenticateUser.call([])

    assert conn.assigns.current_user.id == user.id
    refute conn.halted
  end

  test "returns 401 and halts when the bearer token is missing", %{conn: conn} do
    conn = AuthenticateUser.call(conn, [])

    assert %{
             "errors" => %{
               "detail" => "Unauthorized"
             }
           } = json_response(conn, 401)

    assert conn.halted
  end
end
