require_relative "test_case"

module Skadi::Unit
  class ConfigurationTest < TestCase
    test "default configuration is valid" do
      assert_nothing_raised do
        Skadi.configuration.validate!
      end
    end

    test "invalid configuration raises error in development" do
      Skadi.configuration.cookie_domain = ""

      mock_rails_env("development") do
        assert_raises(Skadi::Configuration::Error) do
          Skadi.configuration.validate!
        end
      end
    end

    test "use_anonymity_sets validates" do
      assert_values_are_valid(:use_anonymity_sets, true, false)

      assert_values_are_invalid(:use_anonymity_sets, nil, "true", "false", 123)
    end

    test "track_users validates" do
      assert_values_are_valid(:track_users, true, false)

      assert_values_are_invalid(:track_users, nil, "true", "false", 123)
    end

    test "anonymity_set_cache_key validates" do
      assert_values_are_valid(:anonymity_set_cache_key, "key", "cache key")

      assert_values_are_invalid(:anonymity_set_cache_key, nil, true, false, 123, "")
    end

    test "anonymity_set_duration validates" do
      assert_values_are_valid(:anonymity_set_duration, 5.minutes, 1.day, 1.hour, 3.weeks)

      assert_values_are_invalid(:anonymity_set_duration, nil, "1 day", 123, true, false)
    end

    test "anonymity_set_reset_hour validates" do
      assert_values_are_valid(:anonymity_set_reset_hour, false, 0, 4, 23)

      assert_values_are_invalid(:anonymity_set_reset_hour, nil, "2pm", 123, true)
    end

    test "visit_duration validates" do
      assert_values_are_valid(:visit_duration, 5.minutes, 1.day, 1.hour, 3.weeks)

      assert_values_are_invalid(:visit_duration, nil, "1 day", 123, true, false)
    end

    test "user_model validates" do
      assert_values_are_valid(:user_model, nil, "DummyUser")

      assert_values_are_invalid(:user_model, Class.new, "Class", :DummyUser, true, false)
    end

    test "user_controller_method validates" do
      assert_values_are_valid(:user_controller_method, nil, :current_user, :current_user_controller_method)

      assert_values_are_invalid(:user_controller_method, "Current.user", "current_user", true, false)
    end

    test "dashboard_view_controller_method validates" do
      assert_values_are_valid(:dashboard_view_controller_method, nil, :current_user, :current_user_controller_method)

      assert_values_are_invalid(:dashboard_view_controller_method, "Current.user", "current_user", true, false)
    end

    test "dashboard_edit_controller_method validates" do
      assert_values_are_valid(:dashboard_edit_controller_method, nil, :current_user, :current_user_controller_method)

      assert_values_are_invalid(:dashboard_edit_controller_method, "Current.user", "current_user", true, false)
    end

    test "dashboard_dangerously_use_sql_controller_method validates" do
      assert_values_are_valid(:dashboard_dangerously_use_sql_controller_method, nil, :current_user, :current_user_controller_method)

      assert_values_are_invalid(:dashboard_dangerously_use_sql_controller_method, "Current.user", "current_user", true, false)
    end

    test "use_query_param_whitelist validates" do
      assert_values_are_valid(:use_query_param_whitelist, true, false)

      assert_values_are_invalid(:use_query_param_whitelist, nil, "true", "false", 123)
    end

    test "query_param_whitelist validates" do
      assert_values_are_valid(:query_param_whitelist, [], [ :symbol ], [ :two, :symbols ])

      assert_values_are_invalid(:query_param_whitelist, [ "string" ], [ :symbol, "string" ], :symbol, { symbol: true }, true, false)
    end

    test "database validates" do
      assert_values_are_valid(:database, nil, :primary, :skadi)

      assert_values_are_invalid(:database, "primary", { database: :primary }, true, false, 1)
    end

    test "dashboard_database validates" do
      assert_values_are_valid(:dashboard_database, nil, :skadi_readonly)

      assert_values_are_invalid(:dashboard_database, "skadi_readonly", { database: :primary }, true, false, 1)
    end

    test "store_domain_in_views validates" do
      assert_values_are_valid(:store_domain_in_views, true, false)

      assert_values_are_invalid(:store_domain_in_views, nil, "true", "false", 123)
    end

    test "max_tracking_payload_size validates" do
      assert_values_are_valid(:max_tracking_payload_size, 1000, 5000, 10000)

      assert_values_are_invalid(:max_tracking_payload_size, nil, "1000", 0, true, false)
    end

    test "tracking_rate_limit validates" do
      assert_values_are_valid(:tracking_rate_limit, nil, 1, 200, 10000)

      assert_values_are_invalid(:tracking_rate_limit, "200", 0, -1, 1.5, true, false)
    end

    test "tracking_rate_limit_period validates" do
      assert_values_are_valid(:tracking_rate_limit_period, 1.second, 1.minute, 1.hour)

      assert_values_are_invalid(:tracking_rate_limit_period, nil, 60, "1 minute", 0.seconds, true)
    end

    test "cookie_domain validates" do
      assert_values_are_valid(:cookie_domain, nil, "example.com", ".example.com", "subdomain.example.com")

      assert_values_are_invalid(:cookie_domain, "", 0, true, false)
    end

    test "track_bots validates" do
      assert_values_are_valid(:track_bots, true, false)

      assert_values_are_invalid(:track_bots, nil, "true", "false", 123)
    end

    test "count_bots validates" do
      assert_values_are_valid(:count_bots, true, false)

      assert_values_are_invalid(:count_bots, nil, "true", "false", 123)
    end

    private def assert_values_are_valid(attribute, *values)
      values.each do |value|
        Skadi.configuration.send("#{attribute}=", value)

        assert_nothing_raised do
          Skadi.configuration.validate!
        end
      end
    end

    private def assert_values_are_invalid(attribute, *values)
      values.each do |value|
        Skadi.configuration.send("#{attribute}=", value)

        error = assert_raises(Skadi::Configuration::Error) do
          Skadi.configuration.validate!
        end

        assert_match("Skadi.configuration.#{attribute} error!", error.message, "Expected error message for #{attribute}=#{value.inspect}")
      end
    end

    private def mock_rails_env(env)
      Rails.env = env
      begin
        yield
      ensure
        Rails.env = "test"
      end
    end
  end
end
