defmodule LibraryLendingApi.Lending do
  alias Ecto.Changeset
  import Ecto.Query
  alias LibraryLendingApi.Accounts.User
  alias LibraryLendingApi.Catalog.Book
  alias LibraryLendingApi.Lending.Loan
  alias LibraryLendingApi.Lending.Fine
  alias LibraryLendingApi.Lending.Reservation
  alias LibraryLendingApi.Repo

  def borrow_book(%User{} = user, book_id) do
    Repo.transaction(fn ->
      book = get_book_for_update(book_id)

      case book do
        nil ->
          Repo.rollback(:book_not_found)

        %Book{available_copies: copies} = book
        when copies > 0 ->
          borrow_avalable_book(user, book)

        _book ->
          Repo.rollback(:book_unavailable)
      end
    end)
  end

  defp borrow_avalable_book(user, book) do
    update_result =
      book
      |> Changeset.change(available_copies: book.available_copies - 1)
      |> Repo.update()

    case update_result do
      {:ok, _updated_book} -> create_loan(user, book)
      {:error, changeset} -> Repo.rollback(changeset)
    end
  end

  defp create_loan(user, book) do
    borrowed_at =
      DateTime.utc_now()
      |> DateTime.truncate(:second)

    due_at =
      DateTime.add(borrowed_at, 14 * 24 * 60 * 60, :second)

    attrs = %{
      user_id: user.id,
      book_id: book.id,
      status: "active",
      borrowed_at: borrowed_at,
      due_at: due_at
    }

    result =
      %Loan{}
      |> Loan.borrow_changeset(attrs)
      |> Repo.insert()

    case result do
      {:ok, loan} -> loan
      {:error, changeset} -> Repo.rollback(changeset)
    end
  end

  defp get_book_for_update(book_id) do
    from(book in Book, where: book.id == ^book_id, lock: "FOR UPDATE") |> Repo.one()
  end

  def list_user_loans(%User{id: user_id}) do
    query =
      from loan in Loan,
        where: loan.user_id == ^user_id,
        order_by: [asc: loan.id]

    Repo.all(query)
  end

  def return_book(%User{id: user_id}, loan_id) do
    Repo.transaction(fn ->
      loan = get_user_loan_for_update(user_id, loan_id)

      case loan do
        nil ->
          Repo.rollback(:loan_not_found)

        %Loan{status: "active"} = loan ->
          return_active_loan(loan)

        _loan ->
          Repo.rollback(:loan_not_returnable)
      end
    end)
  end

  defp get_user_loan_for_update(user_id, loan_id) do
    query =
      from loan in Loan,
        where:
          loan.id == ^loan_id and
            loan.user_id == ^user_id,
        lock: "FOR UPDATE"

    Repo.one(query)
  end

  defp return_active_loan(loan) do
    book = get_book_for_update(loan.book_id)

    case book do
      nil ->
        Repo.rollback(:book_not_found)

      book ->
        update_returned_loan_and_book(loan, book)
    end
  end

  defp update_returned_loan_and_book(loan, book) do
    returned_at = DateTime.utc_now() |> DateTime.truncate(:second)

    attrs = %{
      status: "returned",
      returned_at: returned_at,
      fine_cents: Fine.amount_cents(loan.due_at, returned_at)
    }

    loan_result =
      loan
      |> Changeset.change(attrs)
      |> Repo.update()

    case loan_result do
      {:ok, returned_loan} -> restore_available_copies(returned_loan, book)
      {:error, changeset} -> Repo.rollback(changeset)
    end
  end

  defp restore_available_copies(returned_loan, book) do
    book_result =
      book
      |> Changeset.change(available_copies: book.available_copies + 1)
      |> Repo.update()

    case book_result do
      {:ok, _updated_book} ->
        returned_loan

      {:error, changeset} ->
        Repo.rollback(changeset)
    end
  end

  def reserve_book(%User{id: user_id}, book_id) do
    Repo.transaction(fn ->
      case get_book_for_update(book_id) do
        nil ->
          Repo.rollback(:book_not_found)

        %Book{available_copies: 0} ->
          attrs = %{user_id: user_id, book_id: book_id}

          case %Reservation{} |> Reservation.changeset(attrs) |> Repo.insert() do
            {:ok, reservation} ->
              reservation

            {:error, changeset} ->
              duplicate? =
                Enum.any?(changeset.errors, fn
                  {:book_id, {_message, opts}} ->
                    opts[:constraint] == :unique and
                      opts[:constraint_name] == "reservations_user_id_book_id_index"

                  _ ->
                    false
                end)

              if duplicate? do
                Repo.rollback(:already_reserved)
              else
                Repo.rollback(changeset)
              end
          end

        %Book{} ->
          Repo.rollback(:book_available)
      end
    end)
  end

  def record_fine_payment(%User{id: user_id}, loan_id) do
    Repo.transaction(fn ->
      case get_user_loan_for_update(user_id, loan_id) do
        nil ->
          Repo.rollback(:loan_not_found)

        %Loan{status: "returned", fine_cents: cents, fine_paid_at: nil} = loan
        when cents > 0 ->
          paid_at = DateTime.utc_now() |> DateTime.truncate(:second)

          case loan
               |> Ecto.Changeset.change(fine_paid_at: paid_at)
               |> Repo.update() do
            {:ok, paid_loan} -> paid_loan
            {:error, changeset} -> Repo.rollback(changeset)
          end

        %Loan{fine_paid_at: %DateTime{}} ->
          Repo.rollback(:fine_already_paid)

        %Loan{} ->
          Repo.rollback(:no_payable_fine)
      end
    end)
  end

  def list_overdue_loans(%DateTime{} = now) do
    query =
      from loan in Loan,
        where: loan.status == "active" and loan.due_at < ^now,
        order_by: [asc: loan.id]

    Repo.all(query)
  end

  def list_overdue_reminder_drafts(now) do
    loans = list_overdue_loans(now)
    loans = Repo.preload(loans, [:user, :book])

    Enum.flat_map(loans, fn loan ->
      case LibraryLendingApi.Lending.OverdueReminder.build(
             loan,
             loan.user.email,
             loan.book.title,
             now
           ) do
        {:ok, draft} -> [draft]
        :skip -> []
      end
    end)
  end

  def record_overdue_reminders(now) do
    timestamp = DateTime.truncate(now, :second)

    rows =
      Enum.map(list_overdue_loans(now), fn loan ->
        %{loan_id: loan.id, inserted_at: timestamp, updated_at: timestamp}
      end)

    {inserted, _} =
      Repo.insert_all(LibraryLendingApi.Lending.OverdueReminderRecord, rows,
        on_conflict: :nothing,
        conflict_target: :loan_id
      )

    inserted
  end
end
