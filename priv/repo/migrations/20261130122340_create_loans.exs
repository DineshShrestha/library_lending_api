defmodule LibraryLendingApi.Repo.Migrations.CreateLoans do
  use Ecto.Migration

  def change do
    create table(:loans) do
      add :user_id, references(:users, on_delete: :nothing), null: false
      add :book_id, references(:books, on_delete: :nothing), null: false
      add :status, :string, null: false, default: "active"
      add :borrowed_at, :utc_datetime, null: false
      add :due_at, :utc_datetime, null: false
      add :returned_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create index(:loans, [:user_id])
    create index(:loans, [:book_id])

    create constraint(:loans, :loans_status_must_be_valid,
             check: "status IN ('active', 'returned')"
           )
  end
end
