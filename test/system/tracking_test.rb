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

    test "navigating multiple pages records verified views" do
      visit system_home_path
      wait_for_verified_views(1)

      click_link "Other page"
      wait_for_verified_views(2)

      click_link "Home page"
      views = wait_for_verified_views(3)

      assert_equal "/system/home", views[0].path
      assert_equal "/system/other", views[0].exit_page
      assert_equal "/system/other", views[1].path
      assert_equal "/system/home", views[1].exit_page
      assert_equal "/system/home", views[2].path
      assert_nil views[2].exit_page
    end

    test "navigating multiple pages with turbo records verified views" do
      visit system_home_path(use_turbo: "1")
      wait_for_verified_views(1)
      page.execute_script("window.__turboMarker = true")

      click_link "Other page"
      wait_for_verified_views(2)

      click_link "Home page"
      views = wait_for_verified_views(3)

      # Ensure variable still exists indicating turbo actually loaded
      assert page.evaluate_script("window.__turboMarker === true"), "expected a Turbo visit, got a full page load"

      assert_equal "/system/home", views[0].path
      assert_equal "/system/other", views[0].exit_page
      assert_equal "/system/other", views[1].path
      assert_equal "/system/home", views[1].exit_page
      assert_equal "/system/home", views[2].path
      assert_nil views[2].exit_page
    end

    test "the first view of a visit records the visit demographics" do
      visit system_home_path
      wait_for_verified_views(1)

      wait_for { (VISIT_DEMOGRAPHICS - demographic_names).empty? }
    end

    test "the first view of a visit with turbo records the visit demographics" do
      visit system_home_path(use_turbo: "1")
      wait_for_verified_views(1)

      wait_for { (VISIT_DEMOGRAPHICS - demographic_names).empty? }
    end

    test "later views in the same visit do not repeat the visit demographics" do
      visit system_home_path
      wait_for_verified_views(1)

      click_link "Other page"
      wait_for_verified_views(2)

      assert_equal 1, Skadi::Demographic.where(name: "Timezone").sum(:count)
    end

    test "later views with turbo in the same visit do not repeat the visit demographics" do
      visit system_home_path(use_turbo: "1")
      wait_for_verified_views(1)

      click_link "Other page"
      wait_for_verified_views(2)

      assert_equal 1, Skadi::Demographic.where(name: "Timezone").sum(:count)
    end

    test "LCP is recorded on page navigation" do
      visit system_home_path
      wait_for_verified_views(1)

      refute Skadi::Demographic.where(name: "LCP").exists?

      click_link "Other page"
      wait_for_verified_views(2)

      assert Skadi::Demographic.where(name: "LCP", uri: "/system/home").exists?
    end

    test "turbo views don't record LCP" do
      visit system_home_path(use_turbo: "1")
      wait_for_verified_views(1)

      click_link "Other page"
      wait_for_verified_views(2)

      # FCP is only recorded for the first page
      assert_equal 1, Skadi::Demographic.where(name: "FCP").sum(:count)
      refute Skadi::Demographic.where(name: "LCP").exists?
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

    test "events and demographics after stored with the correct view after turbo navigation" do
      visit system_home_path(use_turbo: 1)
      wait_for_verified_views(1)

      page.execute_script(<<~JS)
        window.skadi.event("view 1");
        window.skadi.demographic("view 1", "1", true);
      JS

      wait_for { Skadi::Event.exists?(name: "view 1") }
      wait_for { Skadi::Demographic.exists?(name: "view 1") }

      click_link "Other"
      views = wait_for_verified_views(2)

      page.execute_script(<<~JS)
        window.skadi.event("view 2");
        window.skadi.demographic("view 2", "1", true);
      JS

      wait_for { Skadi::Event.exists?(name: "view 2") }
      wait_for { Skadi::Demographic.exists?(name: "view 2") }

      event_1 = Skadi::Event.find_by(name: "view 1")
      event_2 = Skadi::Event.find_by(name: "view 2")

      assert_equal views[0], event_1.view
      assert_equal views[1], event_2.view

      demographic_1 = Skadi::Demographic.find_by(name: "view 1")
      demographic_2 = Skadi::Demographic.find_by(name: "view 2")

      assert_equal "/system/home", demographic_1.uri
      assert_equal "/system/other", demographic_2.uri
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

    test "events and demographics sent on page exit are recorded" do
      visit system_home_path
      wait_for_verified_views(1)

      click_link "Side-effect link"
      views = wait_for_verified_views(2)

      click_link "Side-effect link"
      wait_for { Skadi::Event.where(name: "side-effect link clicked").count == 2 }

      events = Skadi::Event.where(name: "side-effect link clicked")
      demographics = Skadi::Demographic.where(name: "side-effect link clicked")

      assert_equal views[0], events[0].view
      assert_equal "/system/home", demographics[0].uri

      assert_equal views[1], events[1].view
      assert_equal "/system/other", demographics[1].uri
    end

    test "events and demographics sent on turbo page load are recorded" do
      visit system_home_path(use_turbo: 1)
      wait_for_verified_views(1)

      click_link "Side-effect link"
      wait_for_verified_views(2)

      click_link "Side-effect link"
      views = wait_for_verified_views(3)

      events = Skadi::Event.where(name: "side-effect link clicked")
      demographics = Skadi::Demographic.where(name: "side-effect link clicked")

      assert_equal views[0], events[0].view
      assert_equal "/system/home", demographics[0].uri

      assert_equal views[1], events[1].view
      assert_equal "/system/other", demographics[1].uri
    end

    test "window.skadi.consent is sent to the server" do
      visit system_home_path
      wait_for_verified_views(1)

      page.execute_script(<<~JS)
        window.skadi.consent({ cookie: true })
      JS

      wait_for { Skadi::Visit.where(cookies_enabled: true).exists? }
    end

    test "clicking a link records it as the exit page" do
      visit system_other_path
      wait_for_verified_views(1)

      click_link "Home"
      wait_for_verified_views(2)

      click_link "External page"

      views = Skadi::View.order(:id).all

      wait_for { views[1].reload.exit_page.present? }

      assert_equal "/system/other", views[0].path
      assert_equal "/system/home", views[0].exit_page
      assert_equal "/system/home", views[1].path
      assert_equal "example.com/", views[1].exit_page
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

    test "turbo with the route version of the tag" do
      visit system_route_tag_path(use_turbo: 1)
      wait_for_verified_views(1)

      wait_for { (VISIT_DEMOGRAPHICS - demographic_names).empty? }
      wait_for { demographic_names.include?("FCP") }

      page.execute_script("window.__turboMarker = true")

      click_link "Route tag"
      views = wait_for_verified_views(2)

      # Ensure variable still exists indicating turbo actually loaded
      assert page.evaluate_script("window.__turboMarker === true"), "expected a Turbo visit, got a full page load"

      assert_equal "/system/route_tag", views[0].path
      assert_equal "/system/route_tag", views[1].path

      # FCP is only on initial page load, and LCP is never sent
      assert_equal 1, Skadi::Demographic.where(name: "FCP").sum(:count)
      refute Skadi::Demographic.where(name: "LCP").exists?
    end

    test "do_not_track events and demographics are ignored" do
      visit system_do_not_track_path

      click_link "Side-effect link"
      wait_for_verified_views(1)

      assert_equal 0, Skadi::Demographic.where(name: "side-effect link clicked").count
      assert_equal 0, Skadi::Event.where(name: "side-effect link clicked").count

      click_link "Side-effect link"
      wait_for_verified_views(2)

      assert_equal 1, Skadi::Demographic.where(name: "side-effect link clicked").sum(:count)
      assert_equal 1, Skadi::Event.where(name: "side-effect link clicked").count
    end

    test "do_not_track events and demographics are ignored with turbo" do
      visit system_home_path(use_turbo: 1)
      wait_for_verified_views(1)

      page.execute_script(<<~JS)
        window.__turboMarker = true
        window.__beacons = 0
        const send = navigator.sendBeacon.bind(navigator)
        navigator.sendBeacon = (...args) => { window.__beacons++; return send(...args) }
      JS

      click_link "Do not track page"
      assert_text "Page: Do not track"

      # A beacon is sent at the end of the previous page
      assert_equal 1, page.evaluate_script("window.__beacons")

      page.execute_script(<<~JS)
        skadi.consent({cookie: true})
      JS

      # A beacon is sent for the consent request
      assert_equal 2, page.evaluate_script("window.__beacons")

      click_link "Side-effect link"
      wait_for_verified_views(2)

      # A beacon is sent at the beginning of the new page
      assert_equal 3, page.evaluate_script("window.__beacons")

      assert_equal 0, Skadi::Demographic.where(name: "side-effect link clicked").count
      assert_equal 0, Skadi::Event.where(name: "side-effect link clicked").count

      click_link "Side-effect link"
      wait_for_verified_views(3)

      # Ensure variable still exists indicating turbo actually loaded
      assert page.evaluate_script("window.__turboMarker === true"), "expected a Turbo visit, got a full page load"

      assert_equal 1, Skadi::Demographic.where(name: "side-effect link clicked").sum(:count)
      assert_equal 1, Skadi::Event.where(name: "side-effect link clicked").count
    end
  end
end
