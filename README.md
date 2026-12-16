## Local demo: borrow and return a book

Start PostgreSQL, run `mix setup`, then run `mix phx.server`. The examples use `http://localhost:4000`.

1. Register a local demo account with `POST /api/auth/register`. Send a `user` object containing `name`, `email`, and `password`. Expect **201**.
2. Log in with `POST /api/auth/login`. Send `email` and `password` in a `credentials` object. Expect **200**. Keep the returned `data.token` private and use it as your bearer token.
3. In a second terminal, start `iex -S mix`. Create a book with one copy using a fresh ISBN:

   ```elixir
   {:ok, book} = LibraryLendingApi.Catalog.create_book(%{
     title: "Demo Book",
     author: "Demo Author",
     isbn: "9781617295027",
     total_copies: 1
   })
   book.id
   ```

4. Send `POST /api/loans` with `Authorization: Bearer <token>` and JSON `{"loan":{"book_id":1}}`. Replace `1` with your **book ID**. Expect **201** and an `"active"` loan. Save the returned `data.id` as the **loan ID**.
5. Send `POST /api/loans/<loan_id>/return` with the same bearer token. Expect **200** and `"status": "returned"`. A second return of the same loan gives **422** and does not add another copy.

Use `LibraryLendingApi.Repo.reload!(book).available_copies` in IEx to check the inventory: **1 before borrowing → 0 after borrowing → 1 after returning**.

Run `mix test` to verify the API and its edge cases.

## Reservations demo

1. Start the app with `mix phx.server`.
2. Have one member borrow the only copy of a book. Set `BOOK_ID` to that book's ID, not the loan ID.
3. Log in as a different member and store their session token locally as `MEMBER_TOKEN`.
4. Run this request twice without returning the loan between requests:

```bash
curl -i http://localhost:4000/api/reservations \
  -H "Authorization: Bearer $MEMBER_TOKEN" \
  -H 'Content-Type: application/json' \
  -d "{\"reservation\":{\"book_id\":$BOOK_ID}}"
```

The first request returns **201 Created** with the reservation ID, book ID, and member ID. The second returns **409 Conflict** with `"You already reserved this book"`. Reserving does not change available copies.

## Overdue reminder dry run

With local PostgreSQL running, verify the dry run:

```sh
mix test test/library_lending_api/lending_test.exs:404
```

The test creates two overdue loans for one borrower. The first run records two reminders. A later run inserts zero and leaves the original records unchanged. No email is sent.


## Search, pagination, and permissions

- `GET /api/books/search?q=Demo%20Book` matches by title or author, regardless of case, and returns title strings under `data`. Missing or blank `q` returns `400`.
- `GET /api/books?page=1&page_size=2` returns up to two full book records in ID order. Use the book ID to borrow. Without pagination parameters, `GET /api/books` lists all books.
- `DELETE /api/books/:id` requires a signed-in librarian. Requests without a token return `401`; signed-in members receive `403` and the book is not deleted.