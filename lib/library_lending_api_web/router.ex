defmodule LibraryLendingApiWeb.Router do
  use LibraryLendingApiWeb, :router

  pipeline :api do
    plug :accepts, ["json"]
  end

  pipeline :authenticated_api do
    plug LibraryLendingApiWeb.Plugs.AuthenticateUser
  end

  scope "/api", LibraryLendingApiWeb do
    pipe_through :api

    get "/health", HealthController, :index

    post "/books", BookController, :create
    get "/books", BookController, :index
    get "/books/search", BookController, :search
    get "/books/:id", BookController, :show
    delete "/books/:id", BookController, :delete

    post "/auth/register", AuthController, :create
    post "/auth/login", AuthController, :login
  end

  scope "/api", LibraryLendingApiWeb do
    pipe_through [:api, :authenticated_api]

    get "/auth/me", AuthController, :me
    post "/loans", LoanController, :create
    get "/loans", LoanController, :index
    post "/loans/:id/return", LoanController, :return_book

    post "/reservations", ReservationController, :create
  end
end
