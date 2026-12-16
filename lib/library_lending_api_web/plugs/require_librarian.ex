defmodule LibraryLendingApiWeb.Plugs.RequireLibrarian do
  @behaviour Plug

  import Plug.Conn
  alias LibraryLendingApi.Accounts.User
  alias Phoenix.Controller

  def init(opts), do: opts

  def call(conn, _opts) do
    case conn.assigns[:current_user] do
      %User{role: "librarian"} ->
        conn

      _ ->
        conn
        |> put_status(:forbidden)
        |> Controller.json(%{errors: %{detail: "Forbidden"}})
        |> halt()
    end
  end
end
