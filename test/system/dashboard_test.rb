require_relative "test_case"

module System
  class DashboardTest < TestCase
    CONFLICT_MESSAGE = "Someone else has changed this dashboard.".freeze

    test "finishing editing saves the changes without waiting for the save delay" do
      dashboard = create :dashboard, name: "Sales"

      visit skadi.dashboard_path(dashboard)
      click_button "Enable editing"
      fill_in "Dashboard name", with: "Traffic"
      click_button "Finish editing"

      # Shorter than the 3s save delay, so this only passes if finishing editing saves immediately
      wait_for(timeout: 2) { dashboard.reload.name == "Traffic" }
      assert_no_text "Saving your changes..."
    end

    test "successive saves each use the version returned by the previous save" do
      dashboard = create :dashboard, name: "Sales"

      visit skadi.dashboard_path(dashboard)
      click_button "Enable editing"
      fill_in "Dashboard name", with: "Traffic"
      wait_for { dashboard.reload.name == "Traffic" }

      fill_in "Dashboard name", with: "Revenue"
      wait_for { dashboard.reload.name == "Revenue" }

      assert_no_text CONFLICT_MESSAGE
    end

    test "changes made after an earlier save has finished are saved, and nothing is saved without a change" do
      dashboard = create :dashboard, name: "Sales"

      visit skadi.dashboard_path(dashboard)
      click_button "Enable editing"
      fill_in "Dashboard name", with: "Traffic"
      wait_for { dashboard.reload.name == "Traffic" }
      assert_no_text "Saving your changes..."

      click_button "Add chart"
      wait_for { dashboard.reload.configuration[0]["children"].length == 2 }
      assert_no_text "Saving your changes..."

      # Longer than the save delay, so a save triggered by anything other than a change would have happened
      updated_at = dashboard.reload.updated_at_timestamp
      sleep 4
      assert_equal updated_at, dashboard.reload.updated_at_timestamp
    end

    test "a save is rejected when someone else has changed the dashboard, and reloading shows their changes" do
      dashboard = create :dashboard, name: "Sales"

      visit skadi.dashboard_path(dashboard)
      click_button "Enable editing"

      dashboard.update!(name: "Renamed by someone else")

      fill_in "Dashboard name", with: "Traffic"
      click_button "Finish editing"

      assert_text CONFLICT_MESSAGE
      assert_equal "Renamed by someone else", dashboard.reload.name

      click_button "Reload"

      assert_selector "h1", text: "Renamed by someone else"
      assert_no_text CONFLICT_MESSAGE
    end
  end
end
