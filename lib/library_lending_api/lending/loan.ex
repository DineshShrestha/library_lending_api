defmodule LibraryLendingApi.Lending.Loan do
  use Ecto.Schema

  import Ecto.Changeset
  alias LibraryLendingApi.Accounts.User
  alias LibraryLendingApi.Catalog.Book

  schema "loans" do
    field :status, :string, default: "active"
    field :borrowed_at, :utc_datetime
    field :due_at, :utc_datetime
    field :returned_at, :utc_datetime
    field :fine_cents, :integer, default: 0
    field :fine_paid_at, :utc_datetime
    belongs_to :user, User
    belongs_to :book, Book

    timestamps(type: :utc_datetime)
  end

  def borrow_changeset(loan, attrs) do
    loan
    |> cast(attrs, [:user_id, :book_id, :status, :borrowed_at, :due_at])
    |> validate_required([:user_id, :book_id, :status, :borrowed_at, :due_at])
    |> validate_inclusion(:status, ["active"])
    |> foreign_key_constraint(:user_id)
    |> foreign_key_constraint(:book_id)
    |> check_constraint(:status, name: :loans_status_must_be_valid)
  end
end
