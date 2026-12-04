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
  end
end
