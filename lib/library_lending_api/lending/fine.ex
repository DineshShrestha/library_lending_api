defmodule LibraryLendingApi.Lending.Fine do
  @cents_per_period 200
  @microseconds_per_period 86_400_000_000

  def amount_cents(due_at, returned_at) do
    late_us = DateTime.diff(returned_at, due_at, :microsecond)

    if late_us <= 0 do
      0
    else
      periods = div(late_us - 1, @microseconds_per_period) + 1
      periods * @cents_per_period
    end
  end
end
