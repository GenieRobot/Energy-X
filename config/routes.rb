# Routes of the web contract (specs/001-energy-x/contracts/web.md). Owner: T101.
Rails.application.routes.draw do
  root "demo#show"

  scope "run", controller: :runs, as: :run do
    post :advance
    post :reset
    post :blackout
    post :finish_funding
  end

  namespace :phone do
    post "boc/payments" => "payments#create", as: :boc_payments
    post "jinius/orders" => "orders#create", as: :jinius_orders
  end

  namespace :admin do
    resources :projects, only: :create
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
