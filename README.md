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