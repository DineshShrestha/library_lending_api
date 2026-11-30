defmodule LibraryLendingApiWeb.Plugs.AuthenticateUser do
  @behaviour Plug

  import Plug.Conn

  alias LibraryLendingApi.Accounts
  alias Phoenix.Controller

  def init(opts), do: opts

  def call(conn, _opts) do
    authorization_headers =
      get_req_header(conn, "authorization")

    case authorization_headers do
      ["Bearer " <> encoded_token] ->
        decode_token(conn, encoded_token)

      _ ->
        unauthorized(conn)
    end
  end

  defp decode_token(conn, encoded_token) do
    case Base.url_decode64(encoded_token, padding: false) do
      {:ok, raw_token} ->
        find_user(conn, raw_token)

      :error ->
        unauthorized(conn)
    end
  end

  defp find_user(conn, raw_token) do
    user = Accounts.get_user_by_session_token(raw_token)

    case user do
      nil ->
        unauthorized(conn)

      user ->
        assign(conn, :current_user, user)
    end
  end

  defp unauthorized(conn) do
    conn
    |> put_status(:unauthorized)
    |> Controller.json(%{
      errors: %{
        detail: "Unauthorized"
      }
    })
    |> halt()
  end
end
