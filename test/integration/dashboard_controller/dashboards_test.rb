require_relative "test_case"

module Skadi::Integration
  module DashboardController
    class DashboardsTest < TestCase
      test "index lists the dashboards" do
        create :dashboard, name: "Sales", description: "Weekly sales figures"
        create :dashboard, name: "Traffic"

        get skadi.root_path

        assert_response :ok
        assert_see "Sales"
        assert_see "Weekly sales figures"
        assert_see "Traffic"
        assert_see "New dashboard"
      end

      test "index shows an empty state when there are no dashboards" do
        get skadi.root_path

        assert_response :ok
        assert_equal 0, Skadi::Dashboard.count
        assert_see "There are no dashboards yet."
        assert_see "New dashboard"
      end

      test "index hides the new dashboard button without edit permission" do
        ApplicationController.skadi_dashboard_edit = false

        get skadi.root_path

        assert_response :ok
        refute_see "New dashboard"
      end

      test "index is forbidden without view permission" do
        ApplicationController.skadi_dashboard_view = false

        get skadi.root_path

        assert_response :forbidden
      end

      test "index uses the forbidden method without view permission" do
        ApplicationController.skadi_dashboard_view = false
        Skadi.configuration.dashboard_forbidden_method = :redirect_to_auth

        get skadi.root_path

        assert_redirected_to "/auth"
      end

      test "create adds a blank dashboard and redirects to it" do
        post skadi.dashboards_path

        dashboard = Skadi::Dashboard.order(:id).last
        assert_redirected_to skadi.dashboard_path(dashboard)
        assert_equal "New dashboard", dashboard.name
        assert_equal 1, dashboard.configuration.length
        assert_empty dashboard.configuration[0]["children"]
      end

      test "create is forbidden without edit permission" do
        ApplicationController.skadi_dashboard_edit = false

        post skadi.dashboards_path

        assert_response :forbidden
        assert_equal 0, Skadi::Dashboard.count
      end

      test "show returns not found for an unknown dashboard" do
        get skadi.dashboard_path(123)

        assert_response :not_found
      end

      test "show checks view permission before looking up the dashboard" do
        ApplicationController.skadi_dashboard_view = false

        get skadi.dashboard_path(123)

        assert_response :forbidden
      end

      test "show uses the forbidden method for an unknown dashboard without view permission" do
        ApplicationController.skadi_dashboard_view = false
        Skadi.configuration.dashboard_forbidden_method = :redirect_to_auth

        get skadi.dashboard_path(123)

        assert_redirected_to "/auth"
      end

      test "data, update and destroy check view permission before looking up the dashboard" do
        ApplicationController.skadi_dashboard_view = false

        post skadi.dashboard_data_path(123), params: { chart_id: "chart" }, as: :json
        assert_response :forbidden

        post skadi.dashboard_update_path(123), params: { configuration: Skadi::Dashboard.blank_configuration }, as: :json
        assert_response :forbidden

        delete skadi.dashboard_path(123)
        assert_response :forbidden
      end

      test "show passes the dashboard details and paths to the frontend" do
        dashboard = create :dashboard, name: "Sales", description: "Weekly sales figures"

        get skadi.dashboard_path(dashboard)

        assert_response :ok
        assert_select "script[data-dashboard-name=?]", "Sales"
        assert_select "script[data-dashboard-description=?]", "Weekly sales figures"
        assert_select "script[data-fetch-data-path=?]", skadi.dashboard_data_path(dashboard)
        assert_select "script[data-update-dashboard-path=?]", skadi.dashboard_update_path(dashboard)
        assert_select "script[data-delete-dashboard-path=?]", skadi.dashboard_path(dashboard)
        assert_select "script[data-dashboards-index-path=?]", skadi.root_path
        assert_select "script[data-dashboard-updated-at=?]", dashboard.updated_at_timestamp
      end

      test "update returns the new updated_at" do
        dashboard = create :dashboard, updated_at: 1.day.ago
        original_timestamp = dashboard.updated_at_timestamp

        post_dashboard_update dashboard, { name: "Sales", configuration: dashboard.configuration }

        assert_response :ok
        assert_equal dashboard.reload.updated_at_timestamp, response.parsed_body["updated_at"]
        refute_equal original_timestamp, response.parsed_body["updated_at"]
      end

      test "update succeeds when each save uses the updated_at returned by the previous one" do
        dashboard = create :dashboard, updated_at: 1.day.ago

        post_dashboard_update dashboard, { name: "Sales", configuration: dashboard.configuration }
        assert_response :ok

        post skadi.dashboard_update_path(dashboard), params: { updated_at: response.parsed_body["updated_at"], name: "Traffic", configuration: dashboard.configuration }, as: :json
        assert_response :ok
        assert_equal "Traffic", dashboard.reload.name
      end

      test "update rejects a save based on an outdated version" do
        dashboard = create :dashboard, name: "Sales", updated_at: 1.day.ago
        outdated_timestamp = dashboard.updated_at_timestamp
        dashboard.update!(name: "Renamed by someone else")

        post skadi.dashboard_update_path(dashboard), params: { updated_at: outdated_timestamp, name: "Traffic", configuration: Skadi::Dashboard.blank_configuration }, as: :json

        assert_response :conflict
        assert_equal dashboard.reload.updated_at_timestamp, response.parsed_body["updated_at"]
        assert_equal "Renamed by someone else", dashboard.name
        assert_equal Skadi::Dashboard.default_configuration, dashboard.configuration
      end

      test "update rejects a save that differs from the current version by less than a second" do
        dashboard = create :dashboard, name: "Sales"
        outdated_timestamp = Skadi::Dashboard.timestamp(dashboard.updated_at - 0.001)

        post skadi.dashboard_update_path(dashboard), params: { updated_at: outdated_timestamp, name: "Traffic", configuration: dashboard.configuration }, as: :json

        assert_response :conflict
        assert_equal "Sales", dashboard.reload.name
      end

      test "update requires updated_at" do
        dashboard = create :dashboard, name: "Sales"

        post skadi.dashboard_update_path(dashboard), params: { name: "Traffic", configuration: dashboard.configuration }, as: :json

        assert_response :unprocessable_content
        assert_see "The updated_at parameter must be a valid timestamp"
        assert_equal "Sales", dashboard.reload.name
      end

      test "update rejects an invalid updated_at" do
        dashboard = create :dashboard, name: "Sales"

        post skadi.dashboard_update_path(dashboard), params: { updated_at: "yesterday", name: "Traffic", configuration: dashboard.configuration }, as: :json

        assert_response :unprocessable_content
        assert_equal "Sales", dashboard.reload.name
      end

      test "update saves the name and description" do
        dashboard = create :dashboard

        post_dashboard_update dashboard, { name: "Sales", description: "Weekly sales figures", configuration: dashboard.configuration }

        assert_response :ok
        dashboard.reload
        assert_equal "Sales", dashboard.name
        assert_equal "Weekly sales figures", dashboard.description
      end

      test "update keeps the name and description when they are not sent" do
        dashboard = create :dashboard, name: "Sales", description: "Weekly sales figures"

        post_dashboard_update dashboard, { configuration: dashboard.configuration }

        assert_response :ok
        dashboard.reload
        assert_equal "Sales", dashboard.name
        assert_equal "Weekly sales figures", dashboard.description
      end

      test "update rejects a blank name" do
        dashboard = create :dashboard, name: "Sales"

        post_dashboard_update dashboard, { name: "", configuration: dashboard.configuration }

        assert_response :unprocessable_content
        assert_see "Name can't be blank"
        assert_equal "Sales", dashboard.reload.name
      end

      test "update works when the host app raises on unpermitted parameters" do
        with_unpermitted_parameters_raising do
          dashboard = create :dashboard

          post_dashboard_update dashboard, { name: "Sales", configuration: dashboard.configuration }

          assert_response :ok
          assert_equal "Sales", dashboard.reload.name
        end
      end

      test "data works when the host app raises on unpermitted parameters" do
        with_unpermitted_parameters_raising do
          dashboard = create :dashboard
          chart_id = dashboard.configuration[0]["children"][0]["id"]

          post skadi.dashboard_data_path(dashboard), params: { chart_id:, date_from: "2026-01-01" }, as: :json

          assert_response :ok
        end
      end

      test "update only changes the dashboard in the URL" do
        dashboard = create :dashboard, name: "Sales"
        other_dashboard = create :dashboard, name: "Traffic"

        post_dashboard_update dashboard, { name: "Renamed", configuration: Skadi::Dashboard.blank_configuration }

        assert_response :ok
        other_dashboard.reload
        assert_equal "Traffic", other_dashboard.name
        assert_equal Skadi::Dashboard.default_configuration, other_dashboard.configuration
      end

      test "destroy deletes the dashboard" do
        dashboard = create :dashboard

        delete skadi.dashboard_path(dashboard)

        assert_response :ok
        assert_equal 0, Skadi::Dashboard.count
      end

      test "destroy is forbidden without edit permission" do
        ApplicationController.skadi_dashboard_edit = false
        dashboard = create :dashboard

        delete skadi.dashboard_path(dashboard)

        assert_response :forbidden
        assert_equal 1, Skadi::Dashboard.count
      end

      private def with_unpermitted_parameters_raising
        previous = ActionController::Parameters.action_on_unpermitted_parameters
        ActionController::Parameters.action_on_unpermitted_parameters = :raise

        yield
      ensure
        ActionController::Parameters.action_on_unpermitted_parameters = previous
      end
    end
  end
end
