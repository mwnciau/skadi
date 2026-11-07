require_relative "test_case"

module System
  class TrackingTest < TestCase
    VISIT_DEMOGRAPHICS = [ "Timezone", "Locale",  "Screen size", "Input device" ].freeze

    test "loading a page sends a beacon that verifies the view and records the paint timing" do
      visit system_home_path

      view = wait_for_verified_views(1).first

      assert_equal "/system/home", view.path
      wait_for { demographic_names.include?("FCP") }
    end

    test "the first view of a visit records the visit demographics" do
      visit system_home_path
      wait_for_verified_views(1)

      wait_for { (VISIT_DEMOGRAPHICS - demographic_names).empty? }
    end

    test "later views in the same visit do not repeat the visit demographics" do
      visit system_home_path
      wait_for { Skadi::Demographic.where(name: "FCP").sum(:count) == 1 }

      visit system_other_path
      wait_for { Skadi::Demographic.where(name: "FCP").sum(:count) == 2 }

      assert_equal 1, Skadi::Demographic.where(name: "Timezone").sum(:count)
    end

    test "events and demographics sent from window.skadi are stored" do
      visit system_home_path
      wait_for_verified_views(1)

      page.execute_script(<<~JS)
        window.skadi.event("clicked", { button: "signup" });
        window.skadi.demographic("Plan", "free");
      JS

      wait_for { Skadi::Event.exists?(name: "clicked") }
      wait_for { Skadi::Demographic.exists?(name: "Plan", value: "free") }

      event = Skadi::Event.first
      assert_equal "clicked", event.name
      assert_equal({ "button" => "signup" }, event.properties)
      refute_nil event.view

      demographic = Skadi::Demographic.where(name: "Plan").first
      assert_equal "free", demographic.value
      assert_equal 1, demographic.count
      assert_equal "", demographic.uri
    end

    test "sensitive events and action-specific demographics sent from window.skadi are stored" do
      visit system_home_path
      wait_for_verified_views(1)

      page.execute_script(<<~JS)
        window.skadi.event("clicked", { button: "signup" }, true);
        window.skadi.demographic("Plan", "free", true);
      JS

      wait_for { Skadi::Event.exists?(name: "clicked") }
      wait_for { Skadi::Demographic.exists?(name: "Plan", value: "free") }

      event = Skadi::Event.first
      assert_equal "clicked", event.name
      assert_equal({ "button" => "signup" }, event.properties)
      assert_nil event.view

      demographic = Skadi::Demographic.where(name: "Plan").first
      assert_equal "free", demographic.value
      assert_equal 1, demographic.count
      refute_equal "", demographic.uri
    end

    test "window.skadi.consent is sent to the server" do
      visit system_home_path
      wait_for_verified_views(1)

      page.execute_script(<<~JS)
        window.skadi.consent({ cookie: true })
      JS

      wait_for { Skadi::Visit.where(cookies_enabled: true).exists? }
    end

    test "clicking an internal link records it as the exit page" do
      visit system_home_path
      wait_for_verified_views(1)

      click_link "External page"

      wait_for { verified_views.where.not(exit_page: nil).exists? }
    end

    test "a Turbo Drive navigation records a new view" do
      visit system_home_path(use_turbo: "1")
      wait_for_verified_views(1)
      page.execute_script("window.__turboMarker = true")

      click_link "Other page"
      views = wait_for_verified_views(2)

      # Ensure variable still exists indicating turbo actually loaded
      assert page.evaluate_script("window.__turboMarker === true"), "expected a Turbo visit, got a full page load"

      assert_equal "/system/home", views[0].path
      assert_equal "/system/other", views[0].exit_page
      assert_equal "/system/other", views[1].path
      assert_nil views[1].exit_page
    end

    test "the route version of the tag loads the script from its URL and tracks the view" do
      visit system_route_tag_path

      assert_selector "script[src^='/skadi/skadi.js']", visible: :all
      refute_includes page.html, "navigator.sendBeacon"

      view = wait_for_verified_views(1).first

      assert_equal "/system/route_tag", view.path
      wait_for { demographic_names.include?("FCP") }
      wait_for { (VISIT_DEMOGRAPHICS - demographic_names).empty? }
    end
  end
end
