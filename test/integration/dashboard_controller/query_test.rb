require_relative "test_case"

module Skadi::Integration
  module DashboardController
    class QueryTest < TestCase
      DATES = (11..20).map { |it| "2020-01-#{it} 09:13" }

      DATE_TEST_CASES = [
        { count: 10 },
        { count: 5, date_from: "2020-01-16" },
        { count: 5, date_to: "2020-01-15" },
        { count: 5, date_from: "2020-01-12", date_to: "2020-01-16" },
        { count: 1, date_from: "2020-01-13", date_to: "2020-01-13" },
        { count: 0, date_from: "2020-01-01", date_to: "2020-01-05" },
        { count: 0, date_from: "2020-01-16", date_to: "2020-01-12" },
      ]

      test "url date" do
        DATES.each { |date| create :visit, created_at: date }

        chart = build_chart

        DATE_TEST_CASES.each do |testcase|
          assert_results testcase[:count], configuration: chart, **testcase.except(:count)
        end

        # Uniquely here invalid values are ignored rather than causing errors or undefined behaviour
        assert_results 10, configuration: chart, date_from: "2020-01-01", date_to: "invalid"
        assert_results 10, configuration: chart, date_from: "invalid", date_to: "2020-01-31"
      end

      test "chart date" do
        DATES.each { |date| create :visit, created_at: date }

        DATE_TEST_CASES.each do |testcase|
          chart = build_chart(**testcase.except(:count))
          assert_results testcase[:count], configuration: chart
        end
      end

      test "combined dates" do
        DATES.each { |date| create :visit, created_at: date }

        [
          { count: 10 },
          { count: 9, url: { date_from: "2020-01-12" } },
          { count: 8, url: { date_from: "2020-01-12" }, chart: { date_to: "2020-01-19" } },
          { count: 7, url: { date_from: "2020-01-12" }, chart: { date_to: "2020-01-19" }, dataset: { filters: [ { field: "date", operator: ">=", value: "2020-01-13" } ] } },
          { count: 6, url: { date_from: "2020-01-12", date_to: "2020-01-18" }, chart: { date_to: "2020-01-19" }, dataset: { filters: [ { field: "date", operator: ">", value: "2020-01-12" } ] } },
          { count: 5, url: { date_from: "2020-01-12", date_to: "2020-01-18" }, chart: { date_from: "2020-01-14", date_to: "2020-01-19" }, dataset: { filters: [ { field: "date", operator: ">=", value: "2020-01-13" } ] } },
          { count: 4,
            url: { date_from: "2020-01-12", date_to: "2020-01-18" },
            chart: { date_from: "2020-01-14", date_to: "2020-01-19" },
            dataset: { filters: [ { field: "date", operator: ">=", value: "2020-01-13" }, { field: "date", operator: "<=", value: "2020-01-17" } ] },
          },
          { count: 3, chart: { date_from: "2020-01-15" }, dataset: { filters: [ { field: "date", operator: "<=", value: "2020-01-17" } ] } },
          { count: 2, url: { date_from: "2020-01-16" }, dataset: { filters: [ { field: "date", operator: "<", value: "2020-01-18" } ] } },
          { count: 1, chart: { date_from: "2020-01-17" }, dataset: { filters: [ { field: "date", operator: "=", value: "2020-01-17" } ] } },
        ].each do |testcase|
          chart = build_chart(**(testcase[:chart] || {}), dataset: build_dataset(**(testcase[:dataset] || {})))

          assert_results testcase[:count], configuration: chart, **(testcase[:url] || {})
        end
      end

      test "chart time_series" do
        DATES.each { |date| create :visit, created_at: date }

        none = build_chart(time_series: nil)
        daily = build_chart(time_series: "daily")
        weekly = build_chart(time_series: "weekly")
        monthly = build_chart(time_series: "monthly")

        results = results_for_chart(none)
        assert_equal 1, results.length
        assert_equal({ "id" => "dataset-1", "date" => nil, "split" => nil, "count" => 10 }, results[0])

        results = results_for_chart(daily)
        assert_equal 10, results.length
        DATES.each_with_index do |date, index|
          assert_equal({ "id" => "dataset-1", "date" => date[0, 10], "split" => nil, "count" => 1 }, results[index])
        end

        results = results_for_chart(weekly)
        assert_equal 3, results.length
        assert_equal({ "id" => "dataset-1", "date" => "2020-01-06", "split" => nil, "count" => 2 }, results[0])
        assert_equal({ "id" => "dataset-1", "date" => "2020-01-13", "split" => nil, "count" => 7 }, results[1])
        assert_equal({ "id" => "dataset-1", "date" => "2020-01-20", "split" => nil, "count" => 1 }, results[2])

        # Add another visit to span multiple months
        create :visit, created_at: "2020-02-01"

        results = results_for_chart(monthly)
        assert_equal 2, results.length
        assert_equal({ "id" => "dataset-1", "date" => "2020-01-01", "split" => nil, "count" => 10 }, results[0])
        assert_equal({ "id" => "dataset-1", "date" => "2020-02-01", "split" => nil, "count" => 1 }, results[1])
      end

      test "chart count_by" do
        cookie_visit = create :visit, tracking_token: TRACKING_TOKEN, cookies_enabled: true
        cookie_visit_2 = create :visit, tracking_token: TRACKING_TOKEN, cookies_enabled: true

        anonymity_set_visit = create :visit, tracking_token: TRACKING_TOKEN_2, cookies_enabled: false
        anonymity_set_visit_2 = create :visit, tracking_token: TRACKING_TOKEN_2, cookies_enabled: false

        anonymous_visit = create :visit, tracking_token: nil
        anonymous_visit_2 = create :visit, tracking_token: nil

        visits = [ cookie_visit, cookie_visit_2, anonymity_set_visit, anonymity_set_visit_2, anonymous_visit, anonymous_visit_2, nil ]

        visits.each do |visit|
          create :view, visit: visit
          create :event, visit: visit
        end
        create(:event, visit: nil, view: create(:view))

        # Visits cannot be connected to demographics so we just make one
        create :demographic, count: 5

        dataset = build_dataset(type: "visits")
        chart = build_chart(dataset:)

        # Visits: 6 total visits
        dataset.delete("count_by")
        assert_results 6, configuration: chart

        dataset["count_by"] = nil
        assert_results 6, configuration: chart

        dataset["count_by"] = "visits"
        assert_results 6, configuration: chart

        # 2 different non-nil tracking tokens
        dataset["count_by"] = "visitors"
        assert_results 2, configuration: chart

        dataset["type"] = "views"

        dataset.delete("count_by")
        assert_results 8, configuration: chart

        dataset["count_by"] = "views"
        assert_results 8, configuration: chart

        # Count by foreign key
        dataset["count_by"] = "visits"
        assert_results 6, configuration: chart

        # "visitors" should be ignored because the chart isn't joined. Bypass the failing validation to test it.
        dataset["count_by"] = "visitors"
        results = results_for_chart(chart, validate: false)
        assert_equal 8, results.first["count"]

        dataset["count_by"] = "visitors"
        dataset["belongs_to"] = { visits: {} }
        assert_results 2, configuration: chart

        # Events
        dataset["type"] = "events"
        dataset.delete("belongs_to")

        dataset.delete("count_by")
        assert_results 8, configuration: chart

        dataset["count_by"] = "events"
        assert_results 8, configuration: chart

        # Count by foreign key
        dataset["count_by"] = "visits"
        assert_results 6, configuration: chart

        dataset["count_by"] = "views"
        assert_results 1, configuration: chart

        # "visitors" should be ignored because the chart isn't joined. Bypass the failing validation to test it.
        dataset["count_by"] = "visitors"
        results = results_for_chart(chart, validate: false)
        assert_equal 8, results.first["count"]

        dataset["count_by"] = "visitors"
        dataset["belongs_to"] = { visits: {} }
        assert_results 2, configuration: chart

        dataset["type"] = "demographics"
        dataset.delete("belongs_to")
        dataset["count_by"] = "demographics"

        assert_results 5, configuration: chart
      end

      test "dataset split_by" do
        create :view, verb: "GET", created_at: "2020-01-01"
        create :view, verb: "GET", created_at: "2020-01-02"
        create :view, verb: "POST", created_at: "2020-01-01"
        create :view, verb: "POST", created_at: "2020-01-02"
        create :view, verb: "POST", created_at: "2020-01-02"
        create :view, verb: "PUT", created_at: "2020-01-01"

        dataset = build_dataset(type: "views", split_by: [ "verb" ])
        chart = build_chart(dataset: dataset, time_series: "daily")

        results = results_for_chart(chart)
        assert_equal 5, results.length
        assert_equal({ "id" => "dataset-1", "date" => "2020-01-01", "split" => "GET", "count" => 1 }, results[0])
        assert_equal({ "id" => "dataset-1", "date" => "2020-01-01", "split" => "POST", "count" => 1 }, results[1])
        assert_equal({ "id" => "dataset-1", "date" => "2020-01-01", "split" => "PUT", "count" => 1 }, results[2])
        assert_equal({ "id" => "dataset-1", "date" => "2020-01-02", "split" => "GET", "count" => 1 }, results[3])
        assert_equal({ "id" => "dataset-1", "date" => "2020-01-02", "split" => "POST", "count" => 2 }, results[4])
      end

      test "dataset multiple split_by" do
        create :view, controller: "controller 1", verb: "verb 1"
        create :view, controller: "controller 1", verb: "verb 2"
        create :view, controller: "controller 2", verb: "verb 1"
        create :view, controller: "controller 2", verb: "verb 2"

        dataset = build_dataset(type: "views", split_by: %w[controller verb])
        chart = build_chart(dataset: dataset)

        results = results_for_chart(chart)
        assert_equal 4, results.length
        assert_equal({ "id" => "dataset-1", "date" => nil, "split" => "controller 1|~|verb 1", "count" => 1 }, results[0])
        assert_equal({ "id" => "dataset-1", "date" => nil, "split" => "controller 1|~|verb 2", "count" => 1 }, results[1])
        assert_equal({ "id" => "dataset-1", "date" => nil, "split" => "controller 2|~|verb 1", "count" => 1 }, results[2])
        assert_equal({ "id" => "dataset-1", "date" => nil, "split" => "controller 2|~|verb 2", "count" => 1 }, results[3])
      end

      test "dataset boolean filter" do
        create :view, verified: true
        create :view, verified: true
        create :view, verified: false

        dataset = build_dataset(type: "views")
        chart = build_chart(dataset: dataset)

        assert_results 3, configuration: chart

        dataset["filters"] = [ { field: "verified", operator: "=", value: true } ]
        assert_results 2, configuration: chart

        dataset["filters"] = [ { field: "verified", operator: "!=", value: false } ]
        assert_results 2, configuration: chart

        dataset["filters"] = [ { field: "verified", operator: "=", value: false } ]
        assert_results 1, configuration: chart

        dataset["filters"] = [ { field: "verified", operator: "!=", value: true } ]
        assert_results 1, configuration: chart

        dataset["filters"] = [ { field: "verified", operator: "not empty" } ]
        assert_results 3, configuration: chart

        dataset["filters"] = [ { field: "verified", operator: "empty" } ]
        assert_results 0, configuration: chart
      end

      test "dataset date filter" do
        DATES.each { |date| create :visit, created_at: date }

        [
          { count: 10 },
          { count: 10, filters: [ { field: "date", operator: "not empty" } ] },
          { count: 5, filters: [ { field: "date", operator: ">=", value: "2020-01-16" } ] },
          { count: 5, filters: [ { field: "date", operator: "<=", value: "2020-01-15" } ] },
          { count: 5, filters: [ { field: "date", operator: ">", value: "2020-01-11" }, { field: "date", operator: "<", value: "2020-01-17" } ] },
          { count: 2, filters: [ { field: "date", operator: "!=", value: "2020-01-12" }, { field: "date", operator: "<=", value: "2020-01-13" } ] },
          { count: 1, filters: [ { field: "date", operator: ">=", value: "2020-01-13" }, { field: "date", operator: "<=", value: "2020-01-13" } ] },
          { count: 1, filters: [ { field: "date", operator: "=", value: "2020-01-13" } ] },
          { count: 0, filters: [ { field: "date", operator: ">=", value: "2020-01-01" }, { field: "date", operator: "<=", value: "2020-01-05" } ] },
          { count: 0, filters: [ { field: "date", operator: ">=", value: "2020-01-16" }, { field: "date", operator: "<=", value: "2020-01-12" } ] },
          { count: 0, filters: [ { field: "date", operator: "empty" } ] },
        ].each do |testcase|
          chart = build_chart(dataset: build_dataset(**testcase.except(:count)))
          assert_results testcase[:count], configuration: chart
        end
      end

      test "dataset number filter" do
        (1..10).each { |i| create :demographic, value: i.to_s, count: i }

        dataset = build_dataset(type: "demographics")
        chart = build_chart(dataset: dataset)

        assert_results 55, configuration: chart

        dataset["filters"] = [ { field: "count", operator: "=", value: 4 } ]
        assert_results 4, configuration: chart

        dataset["filters"] = [ { field: "count", operator: "!=", value: 5 } ]
        assert_results 50, configuration: chart

        dataset["filters"] = [ { field: "count", operator: ">", value: 3 } ]
        assert_results 49, configuration: chart

        dataset["filters"] = [ { field: "count", operator: "<", value: 3 } ]
        assert_results 3, configuration: chart

        dataset["filters"] = [ { field: "count", operator: ">=", value: 5 } ]
        assert_results 45, configuration: chart

        dataset["filters"] = [ { field: "count", operator: "<=", value: 4 } ]
        assert_results 10, configuration: chart

        dataset["filters"] = [ { field: "count", operator: "not empty" } ]
        assert_results 55, configuration: chart

        dataset["filters"] = [ { field: "count", operator: "empty" } ]
        assert_results 0, configuration: chart
      end

      test "dataset string filter" do
        create_list :visit, 3, utm_source: "source 1"
        create_list :visit, 4, utm_source: "source 2"
        create :visit, utm_source: ""
        create :visit, utm_source: nil

        dataset = build_dataset(type: "visits")
        chart = build_chart(dataset: dataset)

        assert_results 9, configuration: chart

        dataset["filters"] = [ { field: "utm_source", operator: "=", value: "source 1" } ]
        assert_results 3, configuration: chart

        dataset["filters"] = [ { field: "utm_source", operator: "!=", value: "source 2" } ]
        assert_results 5, configuration: chart

        dataset["filters"] = [ { field: "utm_source", operator: "like", value: "sOuRcE 1" } ]
        assert_results 3, configuration: chart

        dataset["filters"] = [ { field: "utm_source", operator: "like", value: "source%" } ]
        assert_results 7, configuration: chart

        dataset["filters"] = [ { field: "utm_source", operator: "not like", value: "source _" } ]
        assert_results 2, configuration: chart

        dataset["filters"] = [ { field: "utm_source", operator: "empty" } ]
        assert_results 2, configuration: chart

        dataset["filters"] = [ { field: "utm_source", operator: "not empty" } ]
        assert_results 7, configuration: chart

        # Test the special cases for empty strings
        dataset["filters"] = [ { field: "utm_source", operator: "=", value: "" } ]
        assert_results 2, configuration: chart

        dataset["filters"] = [ { field: "utm_source", operator: "!=", value: "" } ]
        assert_results 7, configuration: chart
      end

      test "dataset string filter with sql" do
        create :visit, referrer: "example.com/something"
        create :visit, referrer: "example.com/"
        create :visit, referrer: "example.com/something-else"
        create :visit, referrer: "other.example.com/something-new"

        dataset = build_dataset(type: "visits")
        chart = build_chart(dataset: dataset)

        assert_results 4, configuration: chart

        dataset["filters"] = [ { field: "referrer_domain", operator: "=", value: "example.com" } ]
        assert_results 3, configuration: chart

        dataset["filters"] = [ { field: "referrer_domain", operator: "!=", value: "other.example.com" } ]
        assert_results 3, configuration: chart

        dataset["filters"] = [ { field: "referrer_domain", operator: "=", value: "invalid.example.com" } ]
        assert_results 0, configuration: chart

        dataset["filters"] = [ { field: "referrer_domain", operator: "empty" } ]
        assert_results 0, configuration: chart

        dataset["filters"] = [ { field: "referrer_domain", operator: "not empty" } ]
        assert_results 4, configuration: chart
      end

      test "percentage dataset" do
        dataset = build_dataset(id: "12345")
        percentage_dataset = build_dataset(type: "percentage", numerator: "12345", denominator: "12345")
        chart = build_chart(datasets: [ dataset, percentage_dataset ])

        assert_equal [ { "id" => "12345", "date" => nil, "split" => nil, "count" => 0 } ], results_for_chart(chart)
      end

      test "self-referential percentage dataset is handled" do
        # This causes the query to be invalid since percentage datasets are skipped
        percentage_dataset = build_dataset(id: "12345", type: "percentage", numerator: "12345", denominator: "12345")
        chart = build_chart(dataset: percentage_dataset)

        assert_equal [], results_for_chart(chart)
      end

      test "sql dataset" do
        dataset = build_dataset(id: "sql", type: "sql")
        chart = build_chart(time_series: "weekly", dataset: dataset)

        dataset["sql"] = "SELECT '2020-01-11' as date, NULL as split, 1 AS count"
        assert_equal [ { "id" => "sql", "date" => "2020-01-06", "split" => nil, "count" => 1 } ], results_for_chart(chart)

        dataset["sql"] = "SELECT '2020-01-06' as date, NULL as split, 5 AS count UNION ALL SELECT '2020-01-09' as date, NULL as split, 2 AS count"
        assert_equal [ { "id" => "sql", "date" => "2020-01-06", "split" => nil, "count" => 7 } ], results_for_chart(chart)

        dataset["sql"] = "SELECT '2020-01-11' as date, NULL as split, 1 AS count UNION ALL SELECT '2020-01-11' as date, 'one' as split, 2 AS count"
        assert_equal [
          { "id" => "sql", "date" => "2020-01-06", "split" => nil, "count" => 1 },
          { "id" => "sql", "date" => "2020-01-06", "split" => "one", "count" => 2 },
        ], results_for_chart(chart)
      end

      test "sql dataset time_series" do
        DATES.each { |date| create :visit, created_at: date }

        dataset = build_dataset(type: "sql", sql: "SELECT NULL AS split, created_at as date, 1 as count FROM skadi_visits")
        none = build_chart(time_series: nil, dataset: dataset)
        daily = build_chart(time_series: "daily", dataset: dataset)
        weekly = build_chart(time_series: "weekly", dataset: dataset)
        monthly = build_chart(time_series: "monthly", dataset: dataset)

        results = results_for_chart(none)
        assert_equal 1, results.length
        assert_equal({ "id" => "dataset-1", "date" => nil, "split" => nil, "count" => 10 }, results[0])

        results = results_for_chart(daily)
        assert_equal 10, results.length
        DATES.each_with_index do |date, index|
          assert_equal({ "id" => "dataset-1", "date" => date[0, 10], "split" => nil, "count" => 1 }, results[index])
        end

        results = results_for_chart(weekly)
        assert_equal 3, results.length
        assert_equal({ "id" => "dataset-1", "date" => "2020-01-06", "split" => nil, "count" => 2 }, results[0])
        assert_equal({ "id" => "dataset-1", "date" => "2020-01-13", "split" => nil, "count" => 7 }, results[1])
        assert_equal({ "id" => "dataset-1", "date" => "2020-01-20", "split" => nil, "count" => 1 }, results[2])

        # Add another visit to span multiple months
        create :visit, created_at: "2020-02-01"

        results = results_for_chart(monthly)
        assert_equal 2, results.length
        assert_equal({ "id" => "dataset-1", "date" => "2020-01-01", "split" => nil, "count" => 10 }, results[0])
        assert_equal({ "id" => "dataset-1", "date" => "2020-02-01", "split" => nil, "count" => 1 }, results[1])
      end

      test "sql dataset results are ordered by date then split" do
        dataset = build_dataset(id: "sql", type: "sql")
        chart = build_chart(time_series: "daily", dataset: dataset)

        # Deliberately return rows out of split/date order, and with no ORDER BY of its own
        dataset["sql"] = <<~SQL
          SELECT 'zebra' as split, '2020-01-15' as date, 1 as count
          UNION ALL SELECT 'apple' as split, '2020-01-20' as date, 3 as count
          UNION ALL SELECT 'apple' as split, '2020-01-10' as date, 2 as count
          UNION ALL SELECT 'zebra' as split, '2020-01-05' as date, 4 as count
        SQL

        assert_equal [
          { "id" => "sql", "date" => "2020-01-05", "split" => "zebra", "count" => 4 },
          { "id" => "sql", "date" => "2020-01-10", "split" => "apple", "count" => 2 },
          { "id" => "sql", "date" => "2020-01-15", "split" => "zebra", "count" => 1 },
          { "id" => "sql", "date" => "2020-01-20", "split" => "apple", "count" => 3 },
        ], results_for_chart(chart)
      end

      test "multiple sql datasets are combined correctly despite each having its own ORDER BY" do
        first = build_dataset(id: "first", type: "sql", sql: "SELECT NULL as split, NULL as date, 3 as count ORDER BY 1")
        second = build_dataset(id: "second", type: "sql", sql: "SELECT NULL as split, NULL as date, 4 as count ORDER BY 2")
        chart = build_chart(datasets: [ first, second ])

        assert_equal [
          { "id" => "first", "date" => nil, "split" => nil, "count" => 3 },
          { "id" => "second", "date" => nil, "split" => nil, "count" => 4 },
        ], results_for_chart(chart)
      end

      test "only fields marked with filter: true can be filtered" do
        create :view, controller: "one", action: "one"
        create :view, controller: "one", action: "two"

        # `controller_and_action` is not marked as filterable so it should be ignored
        dataset = build_dataset(type: "views", filters: [ { field: "controller_and_action", operator: "=", value: "one::two" } ])
        chart = build_chart(id: "chart", dataset: dataset)
        dashboard = build_dashboard(tab: build_tab(chart:))
        dashboard.save!(validate: false)

        assert_results 2, dashboard:, chart_id: "chart"
      end

      test "only fields marked with split: true can be split" do
        create :view, controller: "one", action: "one"
        create :view, controller: "one", action: "two"

        # `action` is not marked as splittable so it should be ignored
        dataset = build_dataset(type: "views", split_by: [ "action" ])
        chart = build_chart(id: "chart", dataset: dataset)

        results = results_for_chart(chart, validate: false)

        assert_equal 1, results.length
      end

      TABLE_COLUMNS = {
        "visits" => %w[id date verified tracked cookies_enabled landing_page referrer_domain utm_source utm_medium utm_term utm_content utm_campaign],
        "views" => %w[id date verified controller action path verb version exit_page],
        "events" => %w[id date name],
        "demographics" => %w[date uri name value count],
      }

      test "table empty selects gets every field" do
        create :view, visit: create(:visit)
        create :event
        create :demographic

        TABLE_COLUMNS.each do |type, columns|
          results = results_for_chart(build_chart(type: "table", dataset: build_dataset(type: type)))

          assert_equal 1, results.length, "Expected one row for the #{type} table chart"
          assert_equal columns, results.first.keys, "Unexpected columns for the #{type} table chart"
        end
      end

      test "table empty selects does not get unselectable fields" do
        create :view

        results = results_for_chart(build_chart(type: "table", dataset: build_dataset(type: "views")))

        refute results.first.key?("controller_and_action")
      end

      test "table selects given fields" do
        create :view

        dataset = build_dataset(type: "views")
        chart = build_chart(type: "table", dataset: dataset)

        dataset["selects"] = [ "verified" ]
        results = results_for_chart(chart)
        assert_equal [ "verified" ], results.first.keys

        dataset["selects"] = [ "id", "path" ]
        results = results_for_chart(chart)
        assert_equal [ "id", "path" ], results.first.keys

        # Order should be preserved
        dataset["selects"] = [ "path", "id" ]
        results = results_for_chart(chart)
        assert_equal [ "path", "id" ], results.first.keys

        dataset["selects"] = [ "controller_and_action" ]
        results = results_for_chart(chart, validate: false)
        assert_equal({ "error" => "No fields selected" }, results.first)

        dataset["selects"] = [ "controller_and_action", "id" ]
        results = results_for_chart(chart, validate: false)
        assert_equal [ "id" ], results.first.keys

        # Fields without the joined table should be ignored
        dataset["selects"] = [ "visits.utm_source" ]
        results = results_for_chart(chart, validate: false)
        assert_equal({ "error" => "No fields selected" }, results.first)

        dataset["selects"] = [ "path", "visits.utm_source" ]
        dataset["belongs_to"] = { visits: {} }
        results = results_for_chart(chart, validate: false)
        assert_equal [ "path", "visits.utm_source" ], results.first.keys

        # Non-joinable tables should be ignored
        dataset["selects"] = [ "events.utm_source" ]
        dataset.delete("belongs_to")
        results = results_for_chart(chart, validate: false)
        assert_equal({ "error" => "No fields selected" }, results.first)

        # Invalid tables should be ignored
        dataset["selects"] = [ "invalid.utm_source" ]
        results = results_for_chart(chart, validate: false)
        assert_equal({ "error" => "No fields selected" }, results.first)
      end

      test "belongs to association" do
        visit = create(:visit, utm_source: "source")
        view = create :view, visit: visit
        create :view, visit: create(:visit, utm_source: "other")
        create :view, visit: nil

        create :event, view: view, visit: nil
        create :event, view: nil, visit: visit
        create :event, view: view, visit: visit

        dataset = build_dataset(type: "views", belongs_to: { visits: { filters: [ { field: "utm_source", operator: "=", value: "source" } ] } })
        chart = build_chart(id: "chart", dataset: dataset)
        assert_results(1, configuration: chart)

        dataset[:belongs_to][:visits] = { split_by: [ "utm_source" ] }
        results = results_for_chart(chart)
        assert_equal 3, results.length
        assert_equal [ "", "other", "source" ], results.pluck("split").map(&:to_s).sort

        # This should test that a left join is made
        dataset[:belongs_to][:visits] = { filters: [ { field: "utm_source", operator: "!=", value: "invalid" } ] }
        assert_results(3, configuration: chart)

        dataset[:belongs_to][:visits] = { filters: [ { field: "utm_source", operator: "not empty" } ] }
        assert_results(2, configuration: chart)

        dataset[:belongs_to][:visits] = { filters: [ { field: "utm_source", operator: "empty" } ] }
        assert_results(1, configuration: chart)

        # These should test that an inner join is made
        dataset[:belongs_to][:visits] = { required: true, filters: [ { field: "utm_source", operator: "!=", value: "invalid" } ] }
        assert_results(2, configuration: chart)

        dataset[:belongs_to][:visits] = { required: true }
        assert_results(2, configuration: chart)

        dataset["type"] = "events"
        dataset.delete(:belongs_to)
        assert_results(3, configuration: chart)

        dataset[:belongs_to] = { visits: { required: true } }
        assert_results(2, configuration: chart)

        dataset[:belongs_to] = { views: { required: true } }
        assert_results(2, configuration: chart)

        dataset[:belongs_to] = { visits: { required: true }, views: { required: true } }
        assert_results(1, configuration: chart)
      end

      test "invalid belongs to association is ignored" do
        create :event, visit: create(:visit, utm_source: "source")
        create :event, visit: create(:visit, utm_source: "other")
        create :event, visit: nil

        dataset = build_dataset(type: "events", belongs_to: { invalid_table: { filters: [ { field: "utm_source", operator: "=", value: "source" } ] } })
        chart = build_chart(id: "chart", dataset: dataset)

        results = results_for_chart(chart, validate: false)
        assert_equal 1, results.length
        assert_equal 3, results[0]["count"]

        # A table in the schema, but not listed as a valid belongs_to table
        dataset[:belongs_to] = { demographics: { required: true } }
        results = results_for_chart(chart, validate: false)
        assert_equal 1, results.length
        assert_equal 3, results[0]["count"]

        # A valid table but with an incorrect type config
        dataset[:belongs_to] = { visits: :invalid }
        results = results_for_chart(chart, validate: false)
        assert_equal 1, results.length
        assert_equal 3, results[0]["count"]

        # A nested belongs_to is ignored
        dataset[:belongs_to] = { views: { belongs_to: { visits: { required: true, filters: [ { field: "utm_source", operator: "empty" } ], split_by: [ "utm_content" ] } } } }
        results = results_for_chart(chart, validate: false)
        assert_equal 1, results.length
        assert_equal 3, results[0]["count"]
      end

      def results_for_chart(chart, validate: true)
        if validate
          post skadi.dashboard_data_path(create(:dashboard)), params: { configuration: chart }, as: :json
        else
          Skadi::Dashboard.delete_all
          dashboard = build_dashboard(tab: build_tab(chart:))
          dashboard.save!(validate: false)

          post skadi.dashboard_data_path(dashboard), params: { chart_id: chart["id"] }, as: :json

          # Clean up the database after adding a potentially invalid chart
          Skadi::Dashboard.delete_all
        end

        assert_response :ok
        raw = JSON.parse(response.body)

        return raw["data"]
      end

      def assert_results(count, dashboard: create(:dashboard), **params)
        post skadi.dashboard_data_path(dashboard), params: { **params }, as: :json

        assert_response :ok
        results = JSON.parse(response.body)

        assert_equal count, results["data"].sum { |it| it["count"] }, "Expected to see #{count} results but got #{results["data"][0]["count"]} at #{caller[0]}"
      end
    end
  end
end
