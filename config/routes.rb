Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Defines the root path route ("/")
  # root "posts#index"

  namespace :api do
    namespace :v1 do
      post "password_resets", to: "password_resets#create"
      patch "password_resets", to: "password_resets#update"
      resources :stores, only: :index
      resources :store_items, only: %i[index create] do
        get :quote, on: :member
        get :trend, on: :member
        post :refresh, on: :member
        resources :prices, only: %i[index create]
      end
      resources :nutrition_matches, only: %i[index update]
      resources :catalog_runs, only: %i[index create show] do
        get :duplicates, on: :collection
        post :retry_photos, on: :collection
        post :pause, on: :member
        post :resume, on: :member
        post :cancel, on: :member
      end
      post "retail/validate", to: "retail#validate_link"
      post "retail/matches", to: "retail#matches"
      resources :retail_imports, only: %i[index create show] do
        post :retry_failed, on: :member
        post :confirm, on: :member
      end
      resources :listing_reviews, only: %i[index create]
      get "items/:id/offers", to: "comparisons#show"
      get "stores/:id/refresh_status", to: "retail#status"
      resources :alternative_groups, only: %i[index show create destroy] do
        post :add, on: :member
        delete "items/:item_id", action: :remove, on: :member
      end
      get "alternative_groups/:id/offers", to: "comparisons#alternatives"
      resources :public_recipes, only: %i[index show], constraints: { id: /\d+/ }
      resources :grocery_invitations, only: %i[index update destroy]
      resources :grocery_lists, only: %i[index create show update destroy] do
        get :basket, on: :member
        resources :trips, only: %i[index show create], controller: :grocery_trips
        resources :grocery_items, only: %i[index create update] do
          patch :link, on: :member
          resources :comments, only: %i[index create], controller: :grocery_comments
        end
        resources :members, only: %i[index create destroy], controller: :grocery_members
      end
      resources :price_watches, only: %i[index create update destroy]
      resources :price_notifications, only: %i[index update]
      resource :session, only: %i[show create destroy]
      resources :users, only: %i[create destroy update], constraints: { id: /\d+/ } do
        resource :store_preferences, only: %i[update destroy], module: :users
        resource :nutrition_goals, only: %i[show update destroy], module: :users
        get "nutrition/daily", to: "users/nutrition#daily"
        get "nutrition/summary", to: "users/nutrition#summary"
        get "nutrition/history", to: "users/nutrition#history"
        get "items/recent", to: "users/items#recent"
        get "items/frequent", to: "users/items#frequent"
        resources :favorite_recipes, only: %i[index create destroy], constraints: { id: /\d+/ }, module: :users
        resources :weight_entries, only: %i[index create update destroy], constraints: { id: /\d+/ }, module: :users
        resources :sessions, only: %i[index destroy], constraints: { id: /\d+/ }, module: :users
        delete "sessions", to: "users/sessions#destroy_all"
        get "export", to: "users/exports#show"
        get "favorite_recipes/membership", to: "users/favorite_recipes#membership"
        resources :favorite_items, only: %i[index create show destroy], constraints: { id: /\d+/ }, module: :users
        get "favorite_items/membership", to: "users/favorite_items#membership"
        resources :food_log_entries, only: %i[index create show destroy update], constraints: { id: /\d+/ }, module: :users do
          post :duplicate, on: :member
          post :copy_day, on: :collection
        end
        resources :recipes, only: %i[index create show update destroy], constraints: { id: /\d+/ }, module: :users do
          get :nutrition, on: :member
          match :cost, on: :member, via: %i[get post], to: "/api/v1/recipe_costs#show"
          match :costs, on: :member, via: %i[get post], to: "/api/v1/recipe_costs#index"
          post :duplicate, on: :member
          resources :recipe_items, only: %i[index create show update destroy], constraints: { id: /\d+/ }, module: :recipes
        end
      end
      resources :items, only: %i[create update destroy show index], constraints: { id: /\d+/ } do
        get :nutrition, on: :member
        get :barcode_lookup, on: :collection
      end
    end
  end
end
