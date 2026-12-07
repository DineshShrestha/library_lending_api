defmodule LibraryLendingApi.Lending.Reservation do
  import Ecto.Changeset
  use Ecto.Schema

  schema "reservations" do
    belongs_to :user, LibraryLendingApi.Accounts.User
    belongs_to :book, LibraryLendingApi.Catalog.Book

    timestamps(type: :utc_datetime)
  end

  def changeset(reservation, attrs) do
    reservation
    |> cast(attrs, [:user_id, :book_id])
    |> validate_required([:user_id, :book_id])
    |> assoc_constraint(:book)
    |> assoc_constraint(:user)
  end
end
