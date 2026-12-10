defmodule LibraryLendingApi.Lending.OverdueReminder do
  alias LibraryLendingApi.Lending.Loan

  def build(%Loan{status: "active", due_at: due_at}, email, title, now) do
    if DateTime.compare(now, due_at) == :gt do
      {:ok,
       %{
         to: email,
         subject: "Overdue library book",
         body: "Please return #{title}. It was due at #{DateTime.to_iso8601(due_at)}."
       }}
    else
      :skip
    end
  end

  def build(%Loan{}, _email, _title, _now), do: :skip
end
