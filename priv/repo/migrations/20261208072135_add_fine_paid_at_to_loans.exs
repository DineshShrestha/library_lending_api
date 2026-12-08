defmodule LibraryLendingApi.Repo.Migrations.AddFinePaidAtToLoans do
  use Ecto.Migration

  def change do
    alter table(:loans) do
      add :fine_paid_at, :utc_datetime
    end
  end
end
