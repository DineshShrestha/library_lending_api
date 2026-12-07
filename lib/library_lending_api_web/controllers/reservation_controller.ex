defmodule LibraryLendingApiWeb.ReservationController do
  use LibraryLendingApiWeb, :controller

  alias LibraryLendingApi.Lending

  def create(conn, %{"reservation" => %{"book_id" => book_id}})
      when is_integer(book_id) and book_id > 0 do
    user = conn.assigns.current_user

    case Lending.reserve_book(user, book_id) do
      {:ok, reseravation} ->
        conn
        |> put_status(201)
        |> json(%{
          data: %{
            id: reseravation.id,
            book_id: reseravation.book_id,
            user_id: reseravation.user_id
          }
        })

      {:error, :book_not_found} ->
        conn
        |> put_status(404)
        |> json(%{
          errors: %{
            detail: "Book not found"
          }
        })

      {:error, :already_reserved} ->
        conn
        |> put_status(409)
        |> json(%{errors: %{detail: "You already reserved this book"}})

      {:error, _reason} ->
        conn
        |> put_status(422)
        |> json(%{
          errors: %{
            detail: "Book could not be reserved"
          }
        })
    end
  end

  def create(conn, _params) do
    conn
    |> put_status(400)
    |> json(%{errors: %{detail: "reservation.book_id is required"}})
  end
end
