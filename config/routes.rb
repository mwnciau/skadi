Skadi::Engine.routes.draw do
  root to: "dashboard#index"

  post "/", to: "tracking#track", as: :tracking_endpoint

  get "/skadi.js", to: "asset#tracking_script", as: :tracking_script
  get "/skadiVisit.js", to: "asset#visit_tracking_script", as: :visit_tracking_script
  get "/dashboard.css", to: "asset#dashboard_css", as: :dashboard_css
  get "/dashboard.js", to: "asset#dashboard_js", as: :dashboard_js

  post "/dashboards", to: "dashboard#create", as: :dashboards

  get "/:id", to: "dashboard#show", as: :dashboard
  delete "/:id", to: "dashboard#destroy"
  post "/:id/update", to: "dashboard#update", as: :dashboard_update
  post "/:id/data", to: "dashboard#data", as: :dashboard_data
end
