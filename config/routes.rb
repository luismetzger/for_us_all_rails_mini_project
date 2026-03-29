Rails.application.routes.draw do
  devise_for :users

  root "dashboard#index"

  resources :time_off_requests
  resources :approvals, only: [ :index ] do
    member do
      post :approve
      post :deny
    end
  end

  namespace :api do
    namespace :v1 do
      resources :time_off_requests, only: [ :index, :show, :create, :update, :destroy ] do
        member do
          post :approve
          post :deny
        end
      end
    end
  end

  get "api-docs",      to: "api_docs#index", as: :api_docs
  get "api-docs/spec", to: "api_docs#spec",  as: :api_docs_spec

  get "up" => "rails/health#show", as: :rails_health_check
end
