require_relative "test_case"

module Skadi::Unit
  class DashboardTest < TestCase
    test "name must be present" do
      dashboard = build :dashboard, name: ""

      assert_not dashboard.valid?
      assert_includes dashboard.errors.full_messages, "Name can't be blank"
    end

    test "blank_configuration is a valid configuration with one empty tab" do
      dashboard = Skadi::Dashboard.new(name: "New dashboard", configuration: Skadi::Dashboard.blank_configuration)

      assert dashboard.valid?, dashboard.errors.full_messages.join("\n")
      assert_equal 1, dashboard.configuration.length
      assert_equal "Tab 1", dashboard.configuration[0]["title"]
      assert_empty dashboard.configuration[0]["children"]
    end

    test "updated_at_timestamp is UTC ISO 8601 with microseconds" do
      dashboard = build :dashboard, updated_at: Time.utc(2026, 12, 4, 10, 30, 15, 123456)

      assert_equal "2026-12-04T10:30:15.123456Z", dashboard.updated_at_timestamp
    end

    test "updated_at_timestamp survives a round trip through the database" do
      dashboard = create :dashboard

      assert_equal dashboard.updated_at_timestamp, Skadi::Dashboard.find(dashboard.id).updated_at_timestamp
    end
  end
end
