require_relative "test_case"

module Skadi::Integration
  module DashboardController
    class PermissionsTest < TestCase
      SQL_DATASET = {
        "id" => "sql-dataset",
        "label" => "SQL",
        "type" => "sql",
        "sql" => "SELECT created_at as date, NULL as split, 1 as count FROM skadi_visits",
      }.freeze

      test "can view with permission" do
        ApplicationController.skadi_dashboard_view = true

        get skadi.dashboard_path(create(:dashboard))

        assert_response :ok
        assert_see "Powered by Skadi"
      end

      test "cannot view without permission" do
        ApplicationController.skadi_dashboard_view = false

        get skadi.dashboard_path(create(:dashboard))

        assert_response :forbidden
      end

      test "cannot view without permission and redirect" do
        ApplicationController.skadi_dashboard_view = false
        Skadi.configuration.dashboard_forbidden_method = :redirect_to_auth

        get skadi.dashboard_path(create(:dashboard))

        assert_redirected_to "/auth"
      end

      test "cannot view without controller method" do
        Skadi.configuration.dashboard_view_controller_method = nil

        get skadi.dashboard_path(create(:dashboard))

        assert_response :forbidden
      end

      test "can fetch data with permission" do
        ApplicationController.skadi_dashboard_view = true

        dashboard = create :dashboard
        chart_id = dashboard.configuration[0]["children"][0]["id"]

        post skadi.dashboard_data_path(dashboard), params: { chart_id: }, as: :json

        assert_response :ok
      end

      test "cannot fetch data without permission" do
        ApplicationController.skadi_dashboard_view = false

        dashboard = create :dashboard
        chart_id = dashboard.configuration[0]["children"][0]["id"]

        post skadi.dashboard_data_path(dashboard), params: { chart_id: }, as: :json

        assert_response :forbidden
      end

      test "cannot fetch data without controller method" do
        Skadi.configuration.dashboard_view_controller_method = nil

        dashboard = create :dashboard
        chart_id = dashboard.configuration[0]["children"][0]["id"]

        post skadi.dashboard_data_path(dashboard), params: { chart_id: }, as: :json

        assert_response :forbidden
      end

      test "can fetch data for specified configuration with edit permission" do
        ApplicationController.skadi_dashboard_view = true
        ApplicationController.skadi_dashboard_edit = true

        create :view

        post skadi.dashboard_data_path(create(:dashboard)), params: { configuration: build_chart(dataset: build_dataset(type: "views")) }, as: :json

        assert_response :ok
        assert_see '"count":1'
      end

      test "cannot fetch data for specified configuration without edit permission" do
        ApplicationController.skadi_dashboard_view = true
        ApplicationController.skadi_dashboard_edit = false

        post skadi.dashboard_data_path(create(:dashboard)), params: { configuration: build_chart }, as: :json

        assert_response :unprocessable_content
        assert_see "The chart_id parameter must be specified"
      end

      test "can preview a new sql dataset with sql permission" do
        ApplicationController.skadi_dashboard_view = true
        ApplicationController.skadi_dashboard_edit = true
        ApplicationController.skadi_dashboard_use_sql = true

        post skadi.dashboard_data_path(create(:dashboard)), params: { configuration: build_chart(dataset: SQL_DATASET) }, as: :json

        assert_response :ok
      end

      test "cannot preview a new sql dataset without sql permission" do
        ApplicationController.skadi_dashboard_view = true
        ApplicationController.skadi_dashboard_edit = true
        ApplicationController.skadi_dashboard_use_sql = false

        post skadi.dashboard_data_path(create(:dashboard)), params: { configuration: build_chart(dataset: SQL_DATASET) }, as: :json

        assert_response :unprocessable_content
        assert_see "Invalid chart configuration"
      end

      test "can see sql dataset errors with sql permission" do
        ApplicationController.skadi_dashboard_view = true
        ApplicationController.skadi_dashboard_edit = true
        ApplicationController.skadi_dashboard_use_sql = true

        chart = build_chart(dataset: build_dataset(type: "sql", sql: "SELECT '"))
        dashboard = build_dashboard(tab: build_tab(chart:))
        dashboard.save!(validate: false)

        post skadi.dashboard_data_path(dashboard), params: { chart_id: chart["id"] }, as: :json

        assert_response :unprocessable_content
        assert_see "SQLException: unrecognized token"
      end

      test "cannot see sql dataset errors without sql permission" do
        ApplicationController.skadi_dashboard_view = true
        ApplicationController.skadi_dashboard_edit = true
        ApplicationController.skadi_dashboard_use_sql = false

        chart = build_chart(dataset: build_dataset(type: "sql", sql: "SELECT '"))
        dashboard = build_dashboard(tab: build_tab(chart:))
        dashboard.save!(validate: false)

        post skadi.dashboard_data_path(dashboard), params: { chart_id: chart["id"] }, as: :json

        assert_response :unprocessable_content
        refute_see "SQLException: unrecognized token"
        assert_see "Something went wrong fetching the data. Please contact a site admin."
      end

      test "can update with permission" do
        ApplicationController.skadi_dashboard_edit = true

        post skadi.dashboard_update_path(create(:dashboard)), params: { configuration: Skadi::Dashboard.default_configuration }, as: :json

        assert_response :ok
      end

      test "cannot update without edit permission" do
        ApplicationController.skadi_dashboard_edit = false

        post skadi.dashboard_update_path(create(:dashboard)), params: { configuration: Skadi::Dashboard.default_configuration }, as: :json

        assert_response :forbidden
      end

      test "cannot update without view permission" do
        ApplicationController.skadi_dashboard_view = false

        post skadi.dashboard_update_path(create(:dashboard)), params: { configuration: Skadi::Dashboard.default_configuration }, as: :json

        assert_response :forbidden
      end

      test "cannot update without controller method" do
        Skadi.configuration.dashboard_edit_controller_method = nil

        post skadi.dashboard_update_path(create(:dashboard)), params: { configuration: Skadi::Dashboard.default_configuration }, as: :json

        assert_response :forbidden
      end

      test "can add a SQL dataset with permission" do
        ApplicationController.skadi_dashboard_edit = true
        ApplicationController.skadi_dashboard_use_sql = true

        dashboard = create :dashboard
        configuration = dashboard.configuration.deep_dup
        configuration[0]["children"][0]["datasets"] << SQL_DATASET

        post skadi.dashboard_update_path(dashboard), params: { configuration: }, as: :json

        assert_response :ok
        assert_equal configuration, dashboard.reload.configuration
      end

      test "cannot add a SQL dataset without permission" do
        ApplicationController.skadi_dashboard_edit = true
        ApplicationController.skadi_dashboard_use_sql = false

        dashboard = create :dashboard
        configuration = dashboard.configuration.deep_dup
        configuration[0]["children"][0]["datasets"] << SQL_DATASET

        post skadi.dashboard_update_path(dashboard), params: { configuration: }, as: :json

        assert_response :unprocessable_content
        assert_see "configuration[0].children[0].datasets[1].sql cannot be modified"
        assert_equal Skadi::Dashboard.default_configuration, dashboard.reload.configuration
      end

      test "can duplicate a SQL dataset without permission" do
        ApplicationController.skadi_dashboard_edit = true
        ApplicationController.skadi_dashboard_use_sql = false

        configuration = Skadi::Dashboard.default_configuration
        configuration[0]["children"][0]["datasets"] << SQL_DATASET
        dashboard = create :dashboard, configuration: configuration

        configuration[0]["children"][0]["datasets"] << SQL_DATASET

        post skadi.dashboard_update_path(dashboard), params: { configuration: }, as: :json

        assert_response :ok
        assert_equal configuration, dashboard.reload.configuration
      end

      test "cannot edit a SQL dataset without permission" do
        ApplicationController.skadi_dashboard_edit = true
        ApplicationController.skadi_dashboard_use_sql = false

        configuration = Skadi::Dashboard.default_configuration
        configuration[0]["children"][0]["datasets"][0] = SQL_DATASET
        dashboard = create :dashboard, configuration: configuration

        new_configuration = configuration.deep_dup
        new_configuration[0]["children"][0]["datasets"][0]["sql"] = "SELECT * FROM skadi_views"

        post skadi.dashboard_update_path(dashboard), params: { configuration: new_configuration }, as: :json

        assert_response :unprocessable_content
        assert_see "configuration[0].children[0].datasets[0].sql cannot be modified"
        assert_equal configuration, dashboard.reload.configuration
      end
    end
  end
end
