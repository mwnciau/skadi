require "test_helper"
require "capybara/cuprite"
require "database_cleaner/core"
require_relative "system_test_helpers"

DatabaseCleaner.clean_with :truncation
DatabaseCleaner.strategy = :transaction

module System
  # System tests use the Cuprite browser to simulate a user clicking and inputting data into the
  # site. System tests are slow and hard to maintain, so we only write the highest value tests.
  class TestCase < ActionDispatch::SystemTestCase
    include SystemTestHelpers

    Capybara.default_max_wait_time = 15
    Capybara.disable_animation = true
    Capybara.javascript_driver = :cuprite
    Capybara.server = :puma, { Silent: true }
    driven_by(
      :cuprite,
      options: {
        headless: true,
        browser_options: {
          "no-sandbox": nil,
        },
        timeout: 15,
        process_timeout: 20,
        pending_connection_errors: false,
      },
    )

    # Always allow clicking on labels
    Capybara.automatic_label_click = true

    # Allow default matchers to use aria attributes
    Capybara.enable_aria_label = true
    Capybara.enable_aria_role = true

    def setup
      super

      @name = "#{self.class.name.delete_prefix("System::").delete_suffix("Test").underscore}_#{name}"

      Rails.cache.clear
      DatabaseCleaner.start
    end

    def teardown
      super

      DatabaseCleaner.clean
      Capybara.reset_sessions!
    end
  end
end
