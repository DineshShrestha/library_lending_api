defmodule LibraryLendingApi.Catalog do
  alias LibraryLendingApi.Catalog.Book
  alias LibraryLendingApi.Repo
  import Ecto.Query

  def create_book(attrs) do
    %Book{}
    |> Book.create_changeset(attrs)
    |> Repo.insert()
  end

  def list_books do
    from(book in Book, order_by: [asc: book.id])
    |> Repo.all()
  end

  def list_books(opts) do
    page = Keyword.fetch!(opts, :page)
    page_size = Keyword.fetch!(opts, :page_size)

    skip = (page - 1) * page_size

    from(book in Book,
      order_by: [asc: book.id],
      offset: ^skip,
      limit: ^page_size
    )
    |> Repo.all()
  end

  def search_books(term) do
    pattern = "%#{term}%"

    from(book in Book,
      where: ilike(book.title, ^pattern) or ilike(book.author, ^pattern),
      select: book.title
    )
    |> Repo.all()
  end

  def get_book(id) do
    from(book in Book, order_by: [asc: book.id])
    |> Repo.get(id)
  end

  def delete_book(id) do
    Repo.delete(id)
  end
end
