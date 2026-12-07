defmodule LibraryLendingApiWeb.LoanController do
  use LibraryLendingApiWeb, :controller

  alias LibraryLendingApi.Lending

  def create(conn, %{"loan" => %{"book_id" => book_id}}) do
    current_user = conn.assigns.current_user

    case Lending.borrow_book(current_user, book_id) do
      {:ok, loan} ->
        conn
        |> put_status(:created)
        |> json(%{
          data: %{
            id: loan.id,
            user_id: loan.user_id,
            book_id: loan.book_id,
            status: loan.status,
            borrowed_at: loan.borrowed_at,
            due_at: loan.due_at
          }
        })

      {:error, :book_not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{
          errors: %{
            detail: "Book not found"
          }
        })

      {:error, :book_unavailable} ->
        conn
        |> put_status(:conflict)
        |> json(%{
          errors: %{
            detail: "Book is unavailable"
          }
        })

      {:error, _reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{
          errors: %{
            detail: "Book could not be borrowed"
          }
        })
    end
  end

  def index(conn, _params) do
    current_user = conn.assigns.current_user
    loans = Lending.list_user_loans(current_user)

    data =
      Enum.map(loans, fn loan ->
        %{
          id: loan.id,
          user_id: loan.user_id,
          book_id: loan.book_id,
          status: loan.status,
          borrowed_at: loan.borrowed_at,
          due_at: loan.due_at,
          returned_at: loan.returned_at
        }
      end)

    json(conn, %{data: data})
  end

  def return_book(conn, %{"id" => loan_id}) do
    current_user = conn.assigns.current_user

    result = Lending.return_book(current_user, loan_id)

    case result do
      {:ok, returned_loan} ->
        json(conn, %{
          data: %{
            id: returned_loan.id,
            book_id: returned_loan.book_id,
            status: returned_loan.status,
            returned_at: returned_loan.returned_at,
            fine_cents: returned_loan.fine_cents
          }
        })

      {:error, _reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{
          errors: %{
            detail: "Loan could not be returned"
          }
        })
    end
  end
end
