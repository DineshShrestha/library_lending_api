defmodule LibraryLendingAPI.Lending.OverdueRemainderTest do
  use ExUnit.Case, async: true

  alias LibraryLendingApi.Lending.{Loan, OverdueReminder}

  test "skips an active loan exactly at its deadline" do
    due_at = ~U[2026-12-10 12:00:00Z]

    loan = %Loan{
      status: "active",
      due_at: due_at
    }

    now = due_at
    email = "reader@example.com"
    title = "Elixir in Action"
    result = OverdueReminder.build(loan, email, title, now)

    assert result == :skip
  end

  test "builds a remainder draft for an active overdue loan" do
    loan = %Loan{status: "active", due_at: ~U[2026-12-10 12:00:00Z]}
    now = ~U[2026-12-10 13:00:00Z]

    result = OverdueReminder.build(loan, "reader@example.com", "Elixir in Action", now)

    assert {:ok, draft} = result
    assert draft.to == "reader@example.com"
    assert draft.body =~ "Elixir in Action"
    assert draft.body =~ "2026-12-10T12:00:00Z"
  end

  test "skips a returned loan even after its deadline" do
    loan = %Loan{status: "returned", due_at: ~U[2026-12-10 12:00:00Z]}
    now = ~U[2026-12-10 13:00:00Z]

    assert :skip = OverdueReminder.build(loan, "reader@example.com", "Elixir in Action", now)
  end
end
