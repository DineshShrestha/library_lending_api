defmodule LibraryLendingApiWeb.BookControllerTest do
  use LibraryLendingApiWeb.ConnCase
  alias LibraryLendingApi.Catalog
  alias LibraryLendingApi.{Accounts, Repo}

  test "POST /api/books creates a book", %{conn: conn} do
    params = %{
      book: %{
        title: "Elixir in Action",
        author: "Sasa Juric",
        isbn: "9781617295027",
        total_copies: 3
      }
    }

    conn = post(conn, ~p"/api/books", params)

    assert %{
             "data" => %{
               "id" => book_id,
               "title" => "Elixir in Action",
               "author" => "Sasa Juric",
               "isbn" => "9781617295027",
               "total_copies" => 3,
               "available_copies" => 3
             }
           } = json_response(conn, 201)

    assert is_integer(book_id)
  end

  test "POST /api/books returns 400 when book parameters are missing", %{conn: conn} do
    conn = post(conn, ~p"/api/books", %{})

    assert %{
             "errors" => %{
               "detail" => "Book parameters are required"
             }
           } = json_response(conn, 400)
  end

  test "GET /api/books returns all books", %{conn: conn} do
    assert {:ok, first_book} =
             Catalog.create_book(%{
               title: "Elixir in Action",
               author: "Sasa Juric",
               isbn: "9781617295027",
               total_copies: 3
             })

    assert {:ok, second_book} =
             Catalog.create_book(%{
               title: "Programming Phoenix",
               author: "Chris McCord",
               isbn: "9781680502268",
               total_copies: 2
             })

    conn = get(conn, ~p"/api/books")

    assert %{
             "data" => books
           } = json_response(conn, 200)

    assert Enum.map(books, & &1["id"]) == [
             first_book.id,
             second_book.id
           ]
  end

  test "GET /api/books/:id returns a book", %{conn: conn} do
    assert {:ok, book} =
             Catalog.create_book(%{
               title: "Elixir in Action",
               author: "Sasa Juric",
               isbn: "9781617295027",
               total_copies: 3
             })

    conn = get(conn, ~p"/api/books/#{book.id}")

    assert %{
             "data" => %{
               "id" => book_id,
               "title" => "Elixir in Action",
               "author" => "Sasa Juric",
               "isbn" => "9781617295027",
               "total_copies" => 3,
               "available_copies" => 3
             }
           } = json_response(conn, 200)

    assert book_id == book.id
  end

  test "GET /api/books/:id returns 404 when the book does not exist", %{conn: conn} do
    conn = get(conn, ~p"/api/books/99999")

    assert %{
             "errors" => %{
               "detail" => "Book not found"
             }
           } = json_response(conn, 404)
  end

  test "DELETE /api/books/:id deletes an existing book", %{conn: conn} do
    {:ok, book} =
      Catalog.create_book(%{
        title: "Elixir in Action",
        author: "Sasa Juric",
        isbn: "9781617295027",
        total_copies: 3
      })

    conn = conn |> sign_in_librarian() |> delete(~p"/api/books/#{book.id}")

    assert response(conn, 204) == ""
    assert Catalog.get_book(book.id) == nil
  end

  test "DELETE /api/books/:id returns 404 when the book does not exist", %{conn: conn} do
    conn = conn |> sign_in_librarian() |> delete(~p"/api/books/999999")

    assert %{
             "errors" => %{
               "detail" => "Book not found"
             }
           } = json_response(conn, 404)
  end

  test "GET /api/books/search returns matching titles", %{conn: conn} do
    assert {:ok, _book} =
             Catalog.create_book(%{
               title: "Programming Phoenix",
               author: "Elixir Team",
               isbn: "9781680502268",
               total_copies: 1
             })

    conn = get(conn, "/api/books/search?q=eLiXiR")
    assert json_response(conn, 200) == %{"data" => ["Programming Phoenix"]}
  end

  test "GET /api/books/search rejects missing or blank q", %{conn: conn} do
    assert %{"errors" => %{"detail" => "Search query is required"}} =
             conn |> get("/api/books/search") |> json_response(400)

    assert %{"errors" => %{"detail" => "Search query is required"}} =
             build_conn() |> get("/api/books/search?q=%20%20") |> json_response(400)
  end

  test "GET /api/books returns page 2 when pagination is requested", %{conn: conn} do
    books =
      for {title, isbn} <- [
            {"Zebra", "9781617295027"},
            {"Mango", "9781680502268"},
            {"Apple", "9781449373320"}
          ] do
        assert {:ok, book} =
                 Catalog.create_book(%{
                   title: title,
                   author: "Test Author",
                   isbn: isbn,
                   total_copies: 1
                 })

        book
      end

    [_, _, apple] = books
    apple_id = apple.id

    conn = get(conn, "/api/books?page=2&page_size=2")

    assert %{"data" => [%{"id" => ^apple_id, "title" => "Apple"}]} = json_response(conn, 200)
  end

  test "GET /api/books rejects invalid pagination" do
    for query <- [
          "page=2",
          "page=2oops&page_size=2",
          "page=0&page_size=2",
          "page=1&page_size=101"
        ] do
      conn = get(build_conn(), "/api/books?#{query}")

      assert %{"errors" => %{"detail" => "Invalid pagination parameters"}} =
               json_response(conn, 400)
    end
  end

  defp sign_in_librarian(conn) do
    {:ok, user} =
      Accounts.register_user(%{
        name: "Test Libraria",
        email: "librarian@example.com",
        password: "password123"
      })

    librarian = user |> Ecto.Changeset.change(role: "librarian") |> Repo.update!()

    token =
      librarian |> Accounts.generate_user_session_token() |> Base.url_encode64(padding: false)

    put_req_header(conn, "authorization", "Bearer #{token}")
  end

  test "DELETE /api/books/:id forbids members and preserves the book", %{conn: conn} do
    assert {:ok, member} =
             Accounts.register_user(%{
               name: "Test Member",
               email: "member@exmaple.com",
               password: "password123"
             })

    assert {:ok, book} =
             Catalog.create_book(%{
               title: "Elixir in Action",
               author: "Sasa Juric",
               isbn: "9781617295027",
               total_copies: 1
             })

    token = member |> Accounts.generate_user_session_token() |> Base.url_encode64(padding: false)

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{token}")
      |> delete(~p"/api/books/#{book.id}")

    assert %{"errors" => %{"detail" => "Forbidden"}} = json_response(conn, 403)
    assert Catalog.get_book(book.id).id == book.id
  end

  test "DELETE /api/books/:id returns 403 for a member and preserves the book", %{conn: conn} do
    {:ok, member} =
      Accounts.register_user(%{
        name: "Member",
        email: "member@example.com",
        password: "password123"
      })

    {:ok, book} =
      Catalog.create_book(%{
        title: "Elixir in action",
        author: "Sasa Juric",
        isbn: "9781617295027",
        total_copies: 1
      })

    token = member |> Accounts.generate_user_session_token() |> Base.url_encode64(padding: false)

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{token}")
      |> delete(~p"/api/books/#{book.id}")

    assert %{"errors" => %{"detail" => "Forbidden"}} = json_response(conn, 403)
    assert Catalog.get_book(book.id) != nil
  end
end
