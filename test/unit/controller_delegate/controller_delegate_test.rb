require_relative "test_case"

module Skadi::Unit
  module ControllerDelegate
    class ControllerDelegateTest < TestCase
      test "demographic with invalid name" do
        error = assert_raises ArgumentError do
          skadi.demographic(nil, "value")
        end

        assert_equal "Skadi::ControllerDelegate.demographic expects String as first parameter, got NilClass", error.message
      end

      test "demographic with invalid value" do
        error = assert_raises ArgumentError do
          skadi.demographic("name", nil)
        end

        assert_equal "Skadi::ControllerDelegate.demographic expects String as second parameter, got NilClass", error.message
      end

      test "event with invalid name" do
        error = assert_raises ArgumentError do
          skadi.event(nil, {})
        end

        assert_equal "Skadi::ControllerDelegate.event expects String as first parameter, got NilClass", error.message
      end

      test "event with invalid properties" do
        error = assert_raises ArgumentError do
          skadi.event("name", nil)
        end

        assert_equal "Skadi::ControllerDelegate.event expects Hash as second parameter, got NilClass", error.message
      end

      test "consent with all true" do
        skadi.expects(:anonymity_set_consent!).with(true).once
        skadi.expects(:cookie_consent!).with(true).once
        skadi.expects(:user_consent!).with(true).once

        skadi.consent(anonymity_set: true, cookie: true, user: true)
      end

      test "consent with all false" do
        skadi.expects(:anonymity_set_consent!).with(false).once
        skadi.expects(:cookie_consent!).with(false).once
        skadi.expects(:user_consent!).with(false).once

        skadi.consent(anonymity_set: false, cookie: false, user: false)
      end

      test "consent with omitted values does not change consent" do
        skadi.expects(:anonymity_set_consent!).never
        skadi.expects(:cookie_consent!).never
        skadi.expects(:user_consent!).never

        skadi.consent
      end
    end
  end
end
