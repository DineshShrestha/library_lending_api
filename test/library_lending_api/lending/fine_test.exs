defmodule LibraryLendingAPI.Lending.FineTest do
  use ExUnit.Case, async: true

  alias LibraryLendingApi.Lending.Fine

  test "charges nothing at or before the deadline" do
    due_at = ~U[2026-12-10 12:00:00Z]

    assert Fine.amount_cents(due_at, DateTime.add(due_at, -1, :second)) == 0
    assert Fine.amount_cents(due_at, due_at) == 0
  end

  test "charges 200 cents per started 24-hour period late" do
    due_at = ~U[2026-12-10 12:00:00Z]
    assert Fine.amount_cents(due_at, DateTime.add(due_at, 1, :second)) == 200
    assert Fine.amount_cents(due_at, DateTime.add(due_at, 86_400, :second)) == 200
    assert Fine.amount_cents(due_at, DateTime.add(due_at, 86_401, :second)) == 400
  end
end
