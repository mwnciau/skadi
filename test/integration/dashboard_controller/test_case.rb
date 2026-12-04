require "integration/test_case"
require "helpers/dashboard_configuration_helper"

module Skadi::Integration
  module DashboardController
    class TestCase < ::Skadi::Integration::TestCase
      include Helpers::DashboardConfigurationHelper

      setup do
        Skadi.configuration.dashboard_view_controller_method = :skadi_dashboard_view
        Skadi.configuration.dashboard_edit_controller_method = :skadi_dashboard_edit
        Skadi.configuration.dashboard_dangerously_use_sql_controller_method = :skadi_dashboard_use_sql

        ApplicationController.skadi_dashboard_view = true
        ApplicationController.skadi_dashboard_edit = true
        ApplicationController.skadi_dashboard_use_sql = true
      end

      # Posts an update based on the dashboard's current version, as the frontend does
      def post_dashboard_update(dashboard, params)
        post skadi.dashboard_update_path(dashboard), params: { updated_at: dashboard.updated_at_timestamp, **params }, as: :json
      end
    end
  end
end
