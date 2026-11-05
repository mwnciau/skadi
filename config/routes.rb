Skadi::Engine.routes.draw do
  root to: "dashboard#show"

  post "/", to: "tracking#track", as: :tracking_endpoint

  get "/skadi.js", to: "asset#tracking_script", as: :tracking_script
  get "/skadiVisit.js", to: "asset#visit_tracking_script", as: :visit_tracking_script
  get "/dashboard.css", to: "asset#dashboard_css", as: :dashboard_css
  get "/dashboard.js", to: "asset#dashboard_js", as: :dashboard_js

  get "/dashboard", to: "dashboard#show", as: :dashboard
  post "/dashboard/update", to: "dashboard#update", as: :dashboard_update

  post "/data", to: "dashboard#data", as: :dashboard_data
end
