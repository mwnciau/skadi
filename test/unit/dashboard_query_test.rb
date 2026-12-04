require_relative "test_case"

module Skadi::Unit
  class DashboardQueryTest < TestCase
    CHART = Skadi::Dashboard.default_configuration[0]["children"][0]

    test "chart_query runs on the dashboard record connection" do
      Skadi::DashboardRecord.expects(:connection).returns(Skadi::ApplicationRecord.connection)

      assert_equal [], Skadi::DashboardQuery.chart_query(CHART, {})[:data].to_a
    end

    test "the dashboard record shares the default connection when no dashboard database is configured" do
      assert_same Skadi::ApplicationRecord.connection, Skadi::DashboardRecord.connection
    end
  end
end
