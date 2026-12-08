defmodule LibraryLendingApiWeb.LoanControllerTest do
  use LibraryLendingApiWeb.ConnCase
  alias LibraryLendingApi.Accounts
  alias LibraryLendingApi.Catalog
  alias LibraryLendingApi.Lending

  test "POST /api/loans borrow a book for the current user", %{conn: conn} do
    assert {:ok, user} =
             Accounts.register_user(%{
               name: "Dinesh",
               email: "dinesh@example.com",
               password: "password123"
             })

    assert {:ok, book} =
             Catalog.create_book(%{
               title: "Elixir in Action",
               author: "Sasa Juric",
               isbn: "9781617295027",
               total_copies: 2
             })

    encoded_token =
      user
      |> Accounts.generate_user_session_token()
      |> Base.url_encode64(padding: false)

    params = %{
      loan: %{
        book_id: book.id
      }
    }

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{encoded_token}")
      |> post(~p"/api/loans", params)

    assert %{
             "data" => %{
               "id" => loan_id,
               "user_id" => user_id,
               "book_id" => book_id,
               "status" => "active",
               "borrowed_at" => borrowed_at,
               "due_at" => due_at
             }
           } = json_response(conn, 201)

    assert is_integer(loan_id)
    assert user_id == user.id
    assert book_id == book.id
    assert is_binary(borrowed_at)
    assert is_binary(due_at)
  end

  test "GET /api/loans returns only the current user's loans", %{conn: conn} do
    assert {:ok, first_user} =
             Accounts.register_user(%{
               name: "First Memeber",
               email: "first@example.com",
               password: "password123"
             })

    assert {:ok, other_user} =
             Accounts.register_user(%{
               name: "Other Memeber",
               email: "other@example.com",
               password: "password123"
             })

    assert {:ok, first_book} =
             Catalog.create_book(%{
               title: "Elixir in Action",
               author: "Sasa Juric",
               isbn: "9781617295027",
               total_copies: 2
             })

    assert {:ok, second_book} =
             Catalog.create_book(%{
               title: "Programming Phoenix",
               author: "Chris McCord",
               isbn: "9781680502268",
               total_copies: 1
             })

    assert {:ok, owned_loan} = Lending.borrow_book(first_user, first_book.id)
    assert {:ok, _other_loan} = Lending.borrow_book(other_user, second_book.id)

    encoded_token =
      first_user
      |> Accounts.generate_user_session_token()
      |> Base.url_encode64(padding: false)

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{encoded_token}")
      |> get(~p"/api/loans")

    assert %{
             "data" => loans
           } = json_response(conn, 200)

    assert Enum.map(loans, & &1["id"]) == [owned_loan.id]
  end

  test "POST /api/loans/:id/return returns 401 without authentication", %{conn: conn} do
    conn = post(conn, ~p"/api/loans/9999/return")

    assert %{
             "errors" => %{
               "detail" => "Unauthorized"
             }
           } = json_response(conn, 401)

    assert conn.halted
  end

  test "POST /api/loans/:id/return returns an owned active loan", %{conn: conn} do
    assert {:ok, user} =
             Accounts.register_user(%{
               name: "Dinesh",
               email: "dinesh@example.com",
               password: "password123"
             })

    assert {:ok, book} =
             Catalog.create_book(%{
               title: "Elixir in Action",
               author: "Sasa Juric",
               isbn: "9781617295027",
               total_copies: 1
             })

    assert {:ok, loan} = Lending.borrow_book(user, book.id)

    token =
      user
      |> Accounts.generate_user_session_token()
      |> Base.url_encode64(padding: false)

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{token}")
      |> post(~p"/api/loans/#{loan.id}/return")

    assert %{
             "data" => %{
               "id" => returned_loan_id,
               "status" => "returned"
             }
           } = json_response(conn, 200)

    assert returned_loan_id == loan.id
    assert json_response(conn, 200)["data"]["fine_cents"] == 0
  end

  test "POST /api/loans/:id/return includes the overdue fine", %{conn: conn} do
    assert {:ok, user} =
             Accounts.register_user(%{
               name: "Dinesh",
               email: "dinesh@example.com",
               password: "password123"
             })

    assert {:ok, book} =
             Catalog.create_book(%{
               title: "Elixir in Action",
               author: "Sasa Juric",
               isbn: "9781617295027",
               total_copies: 1
             })

    assert {:ok, loan} = Lending.borrow_book(user, book.id)

    token =
      user
      |> Accounts.generate_user_session_token()
      |> Base.url_encode64(padding: false)

    due_at =
      DateTime.utc_now()
      |> DateTime.truncate(:second)
      |> DateTime.add(-90_000, :second)

    loan
    |> Ecto.Changeset.change(due_at: due_at)
    |> LibraryLendingApi.Repo.update!()

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{token}")
      |> post(~p"/api/loans/#{loan.id}/return")

    assert LibraryLendingApi.Repo.reload!(loan).fine_cents == 400
    assert json_response(conn, 200)["data"]["fine_cents"] == 400
  end

  test "POST /api/loans/:id/return rejects a second return without adding an extra copy", %{
    conn: conn
  } do
    assert {:ok, user} =
             Accounts.register_user(%{
               name: "Dinesh",
               email: "dinesh@example.com",
               password: "password123"
             })

    assert {:ok, book} =
             Catalog.create_book(%{
               title: "Elixir in Action",
               author: "Sasa Juric",
               isbn: "9781617295027",
               total_copies: 1
             })

    assert {:ok, loan} = Lending.borrow_book(user, book.id)

    token =
      user
      |> Accounts.generate_user_session_token()
      |> Base.url_encode64(padding: false)

    first_conn =
      conn
      |> put_req_header("authorization", "Bearer #{token}")
      |> post(~p"/api/loans/#{loan.id}/return")

    assert first_conn.status == 200

    second_conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{token}")
      |> post(~p"/api/loans/#{loan.id}/return")

    assert json_response(second_conn, 422)["errors"]["detail"] == "Loan could not be returned"

    book_after = LibraryLendingApi.Repo.reload!(book)

    assert book_after.available_copies == 1
  end
end
