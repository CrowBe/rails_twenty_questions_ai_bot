Rails.application.routes.draw do
  root "user_sessions#new"

  resources :user_sessions, only: [:new, :create]
  delete "/logout", to: "user_sessions#destroy", as: :logout
  delete "/destroy_messages", to: "messages#destroy_all", as: :destroy_messages
  post "/messages/start", to: "messages#start", as: :start_messages
  post "/messages/retry", to: "messages#retry", as: :retry_messages
  resources :messages, only: [:index, :create]

  get "up" => "rails/health#show", as: :rails_health_check
end
