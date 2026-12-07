defmodule LibraryLendingApi.Repo.Migrations.AddUniqueIndexToReservations do
  use Ecto.Migration

  def change do
    create unique_index(:reservations, [:user_id, :book_id],
             name: :reservations_user_id_book_id_index
           )
  end
end
