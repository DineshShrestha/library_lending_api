defmodule LibraryLendingApiWeb.BookController do
  use LibraryLendingApiWeb, :controller

  alias LibraryLendingApi.Catalog

  def create(conn, %{"book" => book_params}) do
    case Catalog.create_book(book_params) do
      {:ok, book} ->
        conn
        |> put_status(:created)
        |> json(%{
          data: %{
            id: book.id,
            title: book.title,
            author: book.author,
            isbn: book.isbn,
            total_copies: book.total_copies,
            available_copies: book.available_copies
          }
        })

      {:error, _changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{
          errors: %{
            detail: "Book could not be added"
          }
        })
    end
  end

  def create(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{
      errors: %{
        detail: "Book parameters are required"
      }
    })
  end

  # def index(conn, _params) do
  #   books = Catalog.list_books()

  #   data =
  #     Enum.map(books, fn book ->
  #       %{
  #         id: book.id,
  #         title: book.title,
  #         author: book.author,
  #         isbn: book.isbn,
  #         total_copies: book.total_copies
  #       }
  #     end)

  #   json(conn, %{data: data})
  # end

  def index(conn, params) do
    case {params["page"], params["page_size"]} do
      {nil, nil} ->
        render_books(conn, Catalog.list_books())

      {page, size} when is_binary(page) and is_binary(size) ->
        with {page_number, ""} when page_number in 1..1_000_000 <- Integer.parse(page),
             {page_size, ""} when page_size in 1..100 <- Integer.parse(size) do
          books = Catalog.list_books(page: page_number, page_size: page_size)
          render_books(conn, books)
        else
          _ -> invalid_pagination(conn)
        end

      _ ->
        invalid_pagination(conn)
    end
  end

  defp invalid_pagination(conn) do
    conn
    |> put_status(:bad_request)
    |> json(%{errors: %{detail: "Invalid pagination parameters"}})
  end

  defp render_books(conn, books) do
    data =
      Enum.map(books, fn book ->
        %{
          id: book.id,
          title: book.title,
          author: book.author,
          isbn: book.isbn,
          total_copies: book.total_copies
        }
      end)

    json(conn, %{data: data})
  end

  def search(conn, params) do
    with term when is_binary(term) <- params["q"],
         trimmed when trimmed != "" <- String.trim(term) do
      json(conn, %{data: Catalog.search_books(trimmed)})
    else
      _ ->
        conn
        |> put_status(:bad_request)
        |> json(%{errors: %{detail: "Search query is required"}})
    end
  end

  def show(conn, %{"id" => id}) do
    case Catalog.get_book(id) do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{
          errors: %{
            detail: "Book not found"
          }
        })

      book ->
        json(conn, %{
          data: %{
            id: book.id,
            title: book.title,
            author: book.author,
            isbn: book.isbn,
            total_copies: book.total_copies,
            available_copies: book.available_copies
          }
        })
    end
  end

  def delete(conn, %{"id" => id}) do
    case Catalog.get_book(id) do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{
          errors: %{
            detail: "Book not found"
          }
        })

      book ->
        case Catalog.delete_book(book) do
          {:ok, _delete_book} ->
            send_resp(conn, :no_content, "")

          {:error, _changeset} ->
            conn
            |> put_status(:unprocessable_entity)
            |> json(%{
              errors: %{
                detail: "Book could not be deleted"
              }
            })
        end
    end
  end
end
