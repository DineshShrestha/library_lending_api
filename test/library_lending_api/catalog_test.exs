defmodule LibraryLendingApi.CatalogTest do
  use LibraryLendingApi.DataCase

  alias LibraryLendingApi.Catalog

  test "create_book/1 creates a book with valid attributes" do
    attrs = %{
      title: "Elixir in Action",
      author: "Sasa Juric",
      isbn: "9781617295027",
      total_copies: 3
    }

    assert {:ok, book} = Catalog.create_book(attrs)

    assert book.title == "Elixir in Action"
    assert book.author == "Sasa Juric"
    assert book.isbn == "9781617295027"
    assert book.total_copies == 3
    assert book.available_copies == 3
  end

  test "create_book/1 rejects a non-positive copy count" do
    attrs = %{
      title: "Programming Phoenix",
      author: "Chris McCord",
      isbn: "9781680502268",
      total_copies: 0
    }

    assert {:error, changeset} = Catalog.create_book(attrs)
    assert "must be greater than 0" in errors_on(changeset).total_copies
  end

  test "create_book/1 rejects a duplicate ISBN" do
    attrs = %{
      title: "Elixir in Action",
      author: "Sasa Juric",
      isbn: "9781617295027",
      total_copies: 3
    }

    assert {:ok, _book} = Catalog.create_book(attrs)
    assert {:error, changeset} = Catalog.create_book(attrs)

    assert "has already been taken" in errors_on(changeset).isbn
  end

  test "search_books/1 matches title or author regardless of case" do
    assert {:ok, _} =
             Catalog.create_book(%{
               title: "Elixir in Action",
               author: "Sasa Juric",
               isbn: "9781617295027",
               total_copies: 1
             })

    assert {:ok, _} =
             Catalog.create_book(%{
               title: "Programming Phoenix",
               author: "Elixir Team",
               isbn: "9781680502268",
               total_copies: 1
             })

    assert {:ok, _} =
             Catalog.create_book(%{
               title: "Designing Data-Intensive Applications",
               author: "Martin Kleppmann",
               isbn: "9781449373320",
               total_copies: 1
             })

    assert Enum.sort(Catalog.search_books("eLiXiR")) ==
             ["Elixir in Action", "Programming Phoenix"]
  end

  test "list_books/1 returns page 2 ordered by id" do
    for {title, isbn} <- [
          {"Zebra", "9781617295027"},
          {"Mango", "9781680502268"},
          {"Apple", "9781449373320"}
        ] do
      assert {:ok, _book} =
               Catalog.create_book(%{
                 title: title,
                 author: "Test Author",
                 isbn: isbn,
                 total_copies: 1
               })
    end

    assert [%{title: "Apple"}] = Catalog.list_books(page: 2, page_size: 2)
  end
end
