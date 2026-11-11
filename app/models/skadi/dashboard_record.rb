module Skadi
  # Holds the connection used to run dashboard queries. It has no tables of its own: the dashboard builds its SQL with the
  # other models and only executes it here. It shares Skadi::ApplicationRecord's connection unless
  # Skadi.configuration.dashboard_database is set, in which case the engine connects it to that database.
  class DashboardRecord < ApplicationRecord
    self.abstract_class = true

    ActiveSupport.run_load_hooks(:skadi_dashboard_record, self)
  end
end
