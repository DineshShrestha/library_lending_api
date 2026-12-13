defmodule LibraryLendingApi.Repo.Migrations.CreateOverdueRemainderRecords do
  use Ecto.Migration

  def change do
    create table(:overdue_reminder_records) do
      add :loan_id, references(:loans, on_delete: :nothing), null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:overdue_reminder_records, [:loan_id])
  end
end
