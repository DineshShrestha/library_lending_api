defmodule LibraryLendingApi.LendingTest do
  use LibraryLendingApi.DataCase

  alias LibraryLendingApi.Accounts
  alias LibraryLendingApi.Catalog
  alias LibraryLendingApi.Lending

  test "borrow_book/2 creates an active loan and reduce available copies" do
    assert {:ok, user} =
             Accounts.register_user(%{
               name: "Dinesh",
               email: "dinesh@example.com",
               password: "password123"
             })

    assert {:ok, book} =
             Catalog.create_book(%{
               title: "Elixir in Action",
               author: " Sasa Juric",
               isbn: "9781617295027",
               total_copies: 2
             })

    assert {:ok, loan} = Lending.borrow_book(user, book.id)

    assert loan.user_id == user.id
    assert loan.book_id == book.id
    assert loan.status == "active"
    assert loan.borrowed_at != nil
    assert loan.due_at != nil

    updated_book = Catalog.get_book(book.id)

    assert updated_book.available_copies == 1
  end

  test "borrow_book/2 rejects borrowing when no copies are available" do
    assert {:ok, first_user} =
             Accounts.register_user(%{
               name: "First Member",
               email: "first@example.com",
               password: "password123"
             })

    assert {:ok, second_user} =
             Accounts.register_user(%{
               name: "Second Member",
               email: "second@example.com",
               password: "password123"
             })

    assert {:ok, book} =
             Catalog.create_book(%{
               title: "Programming Phoenix",
               author: "Chris McCord",
               isbn: "9781680502268",
               total_copies: 1
             })

    assert {:ok, _loan} = Lending.borrow_book(first_user, book.id)
    assert {:error, :book_unavailable} = Lending.borrow_book(second_user, book.id)

    updated_book = Catalog.get_book(book.id)

    assert updated_book.available_copies == 0
  end

  test "list_user_loans/1 returns only the user's loans" do
    assert {:ok, first_user} =
             Accounts.register_user(%{
               name: "First Member",
               email: "first@example.com",
               password: "password123"
             })

    assert {:ok, second_user} =
             Accounts.register_user(%{
               name: "Second Member",
               email: "second@example.com",
               password: "password123"
             })

    assert {:ok, first_book} =
             Catalog.create_book(%{
               title: "Elixir in action",
               author: "Sasa Juric",
               isbn: "9781617295027",
               total_copies: 1
             })

    assert {:ok, second_book} =
             Catalog.create_book(%{
               title: "Programming Phoenix",
               author: "Chris McCord",
               isbn: "9781680502268",
               total_copies: 1
             })

    assert {:ok, owned_loan} = Lending.borrow_book(first_user, first_book.id)
    assert {:ok, _other_loan} = Lending.borrow_book(second_user, second_book.id)

    loans = Lending.list_user_loans(first_user)
    assert Enum.map(loans, & &1.id) == [owned_loan.id]
  end

  test "return_book/2 returns on owned active loan and restores a copy" do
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

    assert Catalog.get_book(book.id).available_copies == 0

    assert {:ok, returned_loan} = Lending.return_book(user, loan.id)

    assert returned_loan.status == "returned"

    assert returned_loan.returned_at != nil

    updated_book = Catalog.get_book(book.id)

    assert updated_book.available_copies == 1
    assert returned_loan.fine_cents == 0

    assert {:error, :no_payable_fine} = Lending.record_fine_payment(user, loan.id)

    assert LibraryLendingApi.Repo.reload!(loan).fine_paid_at == nil
  end

  test "reserve_book/2 saves a reservation without changing inventory" do
    {:ok, first_user} =
      Accounts.register_user(%{
        name: "First Member",
        email: "first@example.com",
        password: "password123"
      })

    {:ok, second_user} =
      Accounts.register_user(%{
        name: "Second Member",
        email: "second@example.com",
        password: "password123"
      })

    {:ok, book} =
      Catalog.create_book(%{
        title: "Elixir in Action",
        author: "Sasa Juric",
        isbn: "9781617295027",
        total_copies: 1
      })

    assert {:ok, _loan} = Lending.borrow_book(first_user, book.id)
    assert LibraryLendingApi.Repo.reload!(book).available_copies == 0

    assert {:ok, reseravation} = Lending.reserve_book(second_user, book.id)
    saved = LibraryLendingApi.Repo.reload!(reseravation)
    assert saved.user_id == second_user.id
    assert saved.book_id == book.id
    assert LibraryLendingApi.Repo.reload!(book).available_copies == 0
  end

  test "reserve_book/2 rejects a book with an available copy" do
    {:ok, user} =
      Accounts.register_user(%{
        name: "First Member",
        email: "first@example.com",
        password: "password123"
      })

    {:ok, book} =
      Catalog.create_book(%{
        title: "Elixir in Action",
        author: "Sasa Juric",
        isbn: "9781617295027",
        total_copies: 1
      })

    assert {:error, :book_available} = Lending.reserve_book(user, book.id)

    assert is_nil(
             LibraryLendingApi.Repo.get_by(LibraryLendingApi.Lending.Reservation,
               user_id: user.id,
               book_id: book.id
             )
           )
  end

  test "reserve_book/2 rejects a duplicate reservation" do
    {:ok, first_user} =
      Accounts.register_user(%{
        name: "First Member",
        email: "first@example.com",
        password: "password123"
      })

    {:ok, book} =
      Catalog.create_book(%{
        title: "Elixir in Action",
        author: "Sasa Juric",
        isbn: "9781617295027",
        total_copies: 1
      })

    {:ok, second_user} =
      Accounts.register_user(%{
        name: "Second Member",
        email: "second@example.com",
        password: "password123"
      })

    assert {:ok, _loan} = Lending.borrow_book(first_user, book.id)
    assert LibraryLendingApi.Repo.reload!(book).available_copies == 0
    assert {:ok, _reservation} = Lending.reserve_book(second_user, book.id)
    assert {:error, :already_reserved} = Lending.reserve_book(second_user, book.id)
    assert LibraryLendingApi.Repo.reload!(book).available_copies == 0
  end

  test "return_book/2 saves the overdue fine and restores a copy" do
    alias LibraryLendingApi.Repo

    assert {:ok, user} =
             Accounts.register_user(%{
               name: "Dinesh",
               email: "dinesh@example.com",
               password: "password123"
             })

    assert {:ok, book} =
             Catalog.create_book(%{
               title: "Elixir in Action",
               author: " Sasa Juric",
               isbn: "9781617295027",
               total_copies: 1
             })

    assert {:ok, loan} = Lending.borrow_book(user, book.id)
    assert Repo.reload!(book).available_copies == 0

    due_at =
      DateTime.utc_now()
      |> DateTime.truncate(:second)
      |> DateTime.add(-25 * 60 * 60, :second)

    loan = loan |> Ecto.Changeset.change(due_at: due_at) |> Repo.update!()
    assert {:ok, _returned_loan} = Lending.return_book(user, loan.id)
    assert Map.fetch!(Repo.reload!(loan), :fine_cents) == 400
    assert Repo.reload!(book).available_copies == 1
  end

  test "record_fine_payment/2 marks an overdue fine paid without changing the amount" do
    alias LibraryLendingApi.Repo

    assert {:ok, user} =
             Accounts.register_user(%{
               name: "Dinesh",
               email: "dinesh@example.com",
               password: "password123"
             })

    assert {:ok, book} =
             Catalog.create_book(%{
               title: "Elixir in Action",
               author: " Sasa Juric",
               isbn: "9781617295027",
               total_copies: 1
             })

    assert {:ok, loan} = Lending.borrow_book(user, book.id)
    assert Repo.reload!(book).available_copies == 0

    due_at =
      DateTime.utc_now()
      |> DateTime.truncate(:second)
      |> DateTime.add(-90_000, :second)

    loan = loan |> Ecto.Changeset.change(due_at: due_at) |> Repo.update!()

    assert {:ok, returned_loan} = Lending.return_book(user, loan.id)
    assert returned_loan.fine_cents == 400

    assert {:ok, paid_loan} = Lending.record_fine_payment(user, loan.id)
    assert {:ok, %DateTime{} = paid_at} = Map.fetch(paid_loan, :fine_paid_at)

    saved_loan = Repo.reload!(loan)
    assert saved_loan.fine_paid_at == paid_at
    assert saved_loan.fine_cents == 400

    original_paid_at = DateTime.add(paid_at, -60, :second)

    saved_loan
    |> Ecto.Changeset.change(fine_paid_at: original_paid_at)
    |> Repo.update!()

    assert {:error, :fine_already_paid} = Lending.record_fine_payment(user, loan.id)

    reloaded_loan = Repo.reload!(loan)

    assert reloaded_loan.fine_paid_at == original_paid_at

    assert reloaded_loan.fine_cents == 400
  end

  test "list_overdue_loans/1 returns only active loans past their deadline" do
    alias LibraryLendingApi.Repo
    now = ~U[2026-12-10 13:00:00Z]
    earlier = ~U[2026-12-10 12:00:00Z]

    assert {:ok, book} =
             Catalog.create_book(%{
               title: "Elixir in Action",
               author: "Sasa Juric",
               isbn: "9781617295027",
               total_copies: 3
             })

    borrow_with_deadline = fn email, due_at ->
      assert {:ok, user} =
               Accounts.register_user(%{
                 name: "Test Reader",
                 email: email,
                 password: "password123"
               })

      assert {:ok, loan} = Lending.borrow_book(user, book.id)
      loan = loan |> Ecto.Changeset.change(due_at: due_at) |> Repo.update!()
      {user, loan}
    end

    {_user, overdue} = borrow_with_deadline.("late@example.com", earlier)
    {_user, _due_now} = borrow_with_deadline.("due@example.com", now)
    {user, returned} = borrow_with_deadline.("returned@example.com", earlier)
    assert {:ok, _loan} = Lending.return_book(user, returned.id)

    result = Lending.list_overdue_loans(now)
    assert Enum.map(result, & &1.id) == [overdue.id]

    assert [%{to: "late@example.com"}] =
             Lending.list_overdue_reminder_drafts(now)

    [loan] = Repo.preload(result, [:user, :book])

    assert {:ok, draft} =
             LibraryLendingApi.Lending.OverdueReminder.build(
               loan,
               loan.user.email,
               loan.book.title,
               now
             )

    assert draft.to == "late@example.com"
  end

  test "list_overdue_reminder_drafts/1 returns an empty list when no loans are overdue" do
    now = ~U[2026-12-10 13:00:00Z]
    assert LibraryLendingApi.Lending.list_overdue_reminder_drafts(now) == []
  end

  test "rejects duplicate overdue reminder record for the same name loan" do
    alias LibraryLendingApi.Lending.OverdueReminderRecord
    alias LibraryLendingApi.Repo

    assert {:ok, user} =
             Accounts.register_user(%{
               name: "Dinesh",
               email: "dinesh@example.com",
               password: "password123"
             })

    assert {:ok, book} =
             Catalog.create_book(%{
               title: "Elixir in Action",
               author: " Sasa Juric",
               isbn: "9781617295027",
               total_copies: 1
             })

    assert {:ok, loan} = Lending.borrow_book(user, book.id)

    insert_record = fn ->
      %OverdueReminderRecord{}
      |> OverdueReminderRecord.changeset(%{loan_id: loan.id})
      |> Repo.insert()
    end

    assert {:ok, _record} = insert_record.()
    assert {:error, changeset} = insert_record.()
    assert {_, opts} = changeset.errors[:loan_id]
    assert opts[:constraint] == :unique
  end

  test "record_overdue_reminders/1 records each loan only once" do
    alias LibraryLendingApi.Repo

    assert {:ok, first_book} =
             Catalog.create_book(%{
               title: "Elixir in action",
               author: "Sasa Juric",
               isbn: "9781617295027",
               total_copies: 1
             })

    assert {:ok, second_book} =
             Catalog.create_book(%{
               title: "Programming Phoenix",
               author: "Chris McCord",
               isbn: "9781680502268",
               total_copies: 1
             })

      assert {:ok, user} =
               Accounts.register_user(%{
                 name: "Test Reader",
                 email: "reader@example.com",
                 password: "password123"
               })

      assert {:ok, loan1} = Lending.borrow_book(user, first_book.id)
      assert {:ok, loan2} = Lending.borrow_book(user, second_book.id)

      due_at = ~U[2026-12-10 12:00:00Z]

      for loan <- [loan1, loan2] do
        loan
        |> Ecto.Changeset.change(due_at: due_at)
        |> Repo.update!()
      end

    first_run = ~U[2026-12-10 13:00:00Z]
    second_run = ~U[2026-12-10 14:00:00Z]
    assert length(Lending.list_overdue_loans(first_run)) == 2
    assert Lending.record_overdue_reminders(first_run) == 2
    snapshot = fn -> 
        LibraryLendingApi.Lending.OverdueReminderRecord
        |> Repo.all()
        |> Enum.sort_by(& &1.loan_id)
        |> Enum.map(&{&1.id, &1.loan_id, &1.inserted_at, &1.updated_at})

    
    end
    before_rerun = snapshot.()
    assert Enum.map(before_rerun, &elem(&1, 1)) == Enum.sort([loan1.id, loan2.id])

assert Lending.record_overdue_reminders(second_run) == 0
assert snapshot.() == before_rerun
  end
end
