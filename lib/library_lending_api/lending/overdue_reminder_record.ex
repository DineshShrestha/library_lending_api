defmodule LibraryLendingApi.Lending.OverdueReminderRecord do
  use Ecto.Schema

  import Ecto.Changeset

  schema "overdue_reminder_records" do
    belongs_to :loan, LibraryLendingApi.Lending.Loan
    timestamps(type: :utc_datetime)
  end

  def changeset(overdue_reminder_record, attrs) do
    overdue_reminder_record
    |> cast(attrs, [:loan_id])
    |> validate_required([:loan_id])
    |> assoc_constraint(:loan)
    |> unique_constraint(:loan_id)
  end
end
