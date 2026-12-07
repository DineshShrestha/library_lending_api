defmodule LibraryLendingApi.Repo.Migrations.AddFineCentsToLoans do
  use Ecto.Migration

  def change do
    alter table(:loans) do
      add :fine_cents, :integer, null: false, default: 0
    end
  end
end
