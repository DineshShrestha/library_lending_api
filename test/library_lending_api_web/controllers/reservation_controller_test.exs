defmodule LibraryLendingApiWeb.RerservationTest do
  use LibraryLendingApiWeb.ConnCase

  alias LibraryLendingApi.{Accounts, Catalog, Lending}

  test "POST /api/reservations creates a reservation for an unavailable book", %{conn: conn} do
    {:ok, borrower} =
      Accounts.register_user(%{
        name: "Borrower",
        email: "borrower@example.com",
        password: "password123"
      })

    assert {:ok, member} =
             Accounts.register_user(%{
               name: "Reserving Member",
               email: "reserving-member@example.com",
               password: "password123"
             })

    assert {:ok, book} =
             Catalog.create_book(%{
               title: "Elixir in Action",
               author: "Sasa Juric",
               isbn: "9781617295027",
               total_copies: 1
             })

    assert {:ok, _loan} = Lending.borrow_book(borrower, book.id)

    token =
      member
      |> Accounts.generate_user_session_token()
      |> Base.url_encode64(padding: false)

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{token}")
      |> post("/api/reservations", %{"reservation" => %{"book_id" => book.id}})

    assert %{
             "data" => %{"id" => id, "book_id" => book_id, "user_id" => user_id}
           } = json_response(conn, 201)

    assert is_integer(id)
    assert book_id == book.id
    assert user_id == member.id
  end

  test "POST /api/reservations rejects a second return without adding an extra copy", %{
    conn: conn
  } do
    {:ok, borrower} =
      Accounts.register_user(%{
        name: "Borrower",
        email: "borrower@example.com",
        password: "password123"
      })

    assert {:ok, member} =
             Accounts.register_user(%{
               name: "Reserving Member",
               email: "reserving-member@example.com",
               password: "password123"
             })

    assert {:ok, book} =
             Catalog.create_book(%{
               title: "Elixir in Action",
               author: "Sasa Juric",
               isbn: "9781617295027",
               total_copies: 1
             })

    assert {:ok, _loan} = Lending.borrow_book(borrower, book.id)

    token =
      member
      |> Accounts.generate_user_session_token()
      |> Base.url_encode64(padding: false)

    first_conn =
      conn
      |> put_req_header("authorization", "Bearer #{token}")
      |> post("/api/reservations", %{"reservation" => %{"book_id" => book.id}})

    second_conn =
      build_conn()
      |> put_req_header("authorization", "Bearer #{token}")
      |> post("/api/reservations", %{"reservation" => %{"book_id" => book.id}})

    assert %{"errors" => %{"detail" => "You already reserved this book"}} =
             json_response(second_conn, 409)

    book_after = LibraryLendingApi.Repo.reload!(book)

    assert first_conn.status == 201
    assert book_after.available_copies == 0
  end

  test "POST /api/reservations rejects a book with an available copy", %{conn: conn} do
    assert {:ok, member} =
             Accounts.register_user(%{
               name: "Reserving Member",
               email: "reserving-member@example.com",
               password: "password123"
             })

    assert {:ok, book} =
             Catalog.create_book(%{
               title: "Elixir in Action",
               author: "Sasa Juric",
               isbn: "9781617295027",
               total_copies: 1
             })

    token =
      member
      |> Accounts.generate_user_session_token()
      |> Base.url_encode64(padding: false)

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{token}")
      |> post("/api/reservations", %{"reservation" => %{"book_id" => book.id}})

    assert %{"errors" => %{"detail" => "Book could not be reserved"}} =
             json_response(conn, 422)
  end

  test "POST /api/reservations requires authentication", %{conn: conn} do
    conn = post(conn, "/api/reservations", %{"reservation" => %{"book_id" => 1}})

    assert conn.status == 401
  end

  test "POST /api/reservations rejects an invalid book ID", %{conn: conn} do
    {:ok, member} =
      Accounts.register_user(%{
        name: "Reserving Member",
        email: "reserving-member@example.com",
        password: "password123"
      })

    token =
      member
      |> Accounts.generate_user_session_token()
      |> Base.url_encode64(padding: false)

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{token}")
      |> post("/api/reservations", %{"reservation" => %{"book_id" => "abc"}})

    assert conn.status == 400
  end
end
