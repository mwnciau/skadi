require_relative "test_case"

module Skadi::Integration
  module DashboardController
    class ReadOnlyTest < TestCase
      setup do
        Skadi::DashboardRecord.connects_to(database: { writing: :readonly })
        Skadi.configuration.dashboard_database = :readonly
      end

      teardown do
        Skadi::DashboardRecord.remove_connection
      end

      test "dashboard queries run on the dashboard database" do
        chart_id = Skadi::Dashboard.default_configuration[0]["children"][0]["id"]

        # Record which connection each query of the chart's table ran on
        query_connections = []
        subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") do |event|
          query_connections << event.payload[:connection] if event.payload[:sql].include?("skadi_visits")
        end

        post skadi.dashboard_data_path(create(:dashboard)), params: { chart_id: }, as: :json

        assert_response :ok
        assert_not_empty query_connections
        assert_equal [ "readonly" ], query_connections.map { |connection| connection.pool.db_config.name }.uniq
      ensure
        ActiveSupport::Notifications.unsubscribe(subscriber) if subscriber
      end

      test "a write attempted through the dashboard returns an error" do
        chart_id = Skadi::Dashboard.default_configuration[0]["children"][0]["id"]

        Skadi::DashboardQuery.stubs(:chart_query).raises(ActiveRecord::ReadOnlyError.new("Write query attempted while in readonly mode"))

        post skadi.dashboard_data_path(create(:dashboard)), params: { chart_id: }, as: :json

        assert_response :unprocessable_content
        assert_equal "Dashboard queries are read only.", JSON.parse(response.body)["error"]
      end
    end
  end
end
