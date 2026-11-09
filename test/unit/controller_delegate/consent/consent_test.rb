require_relative "../test_case"

module Skadi::Unit
  module ControllerDelegate
    module Consent
      class ConsentTest < TestCase
        # -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-= #
        #       #consent method tests      #
        # -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-= #

        test "consent with all true" do
          skadi.expects(:anonymity_set_consent!).with(true).once
          skadi.expects(:cookie_consent!).with(true).once
          skadi.expects(:user_consent!).with(true, user_id: nil).once

          skadi.consent(anonymity_set: true, cookie: true, user: true)
        end

        test "consent with all false" do
          skadi.expects(:anonymity_set_consent!).with(false).once
          skadi.expects(:cookie_consent!).with(false).once
          skadi.expects(:user_consent!).with(false, user_id: nil).once

          skadi.consent(anonymity_set: false, cookie: false, user: false)
        end

        test "consent with omitted values does not change consent" do
          skadi.expects(:anonymity_set_consent!).never
          skadi.expects(:cookie_consent!).never
          skadi.expects(:user_consent!).never

          skadi.consent
        end

        test "consent with non-boolean values does not change consent" do
          skadi.expects(:anonymity_set_consent!).never
          skadi.expects(:cookie_consent!).never
          skadi.expects(:user_consent!).never

          # rubocop:disable-next Lint/BooleanSymbol
          [ 1, 0, "true", "false", :true, :false, "1", "0", Class ].each do |it|
            skadi.consent(anonymity_set: it, cookie: it, user: it)
          end
        end

        test "consent with mixed values" do
          skadi.expects(:anonymity_set_consent!).with(false).once
          skadi.expects(:cookie_consent!).never
          skadi.expects(:user_consent!).with(true, user_id: nil).once

          skadi.consent(anonymity_set: false, cookie: nil, user: true)
        end

        # -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-= #
        #    Mixed consent change tests    #
        # -=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-= #

        test "anonymity_set withdrawn, cookie granted" do
          visit = create :visit, tracking_token: anonymity_set, cookies_enabled: false
          other_visit = create :visit, tracking_token: anonymity_set
          skadi._attach(visit: visit)

          skadi.consent(anonymity_set: false, cookie: true)

          # The anonymity set gets anonymised
          assert_nil other_visit.reload.tracking_token
          refute_equal anonymity_set, visit.tracking_token

          # A tracking token is set
          assert_match Skadi::CookieManager::UUID_REGEX, visit.tracking_token
          assert_cookie "skadi_id", visit.tracking_token

          assert visit.cookies_enabled
        end

        test "cookie withdrawn, anonymity_set granted" do
          visit = build :visit, tracking_token: TRACKING_TOKEN, cookies_enabled: true
          skadi._attach(visit: visit)

          skadi.consent(cookie: false, anonymity_set: true)

          assert_equal anonymity_set, visit.tracking_token
          refute visit.cookies_enabled
        end

        test "cookie and anonymity_set withdrawn" do
          visit = build :visit, tracking_token: TRACKING_TOKEN, cookies_enabled: true
          skadi._attach(visit: visit)

          skadi.consent(cookie: false, anonymity_set: false)

          refute visit.cookies_enabled
          assert_cookie "skadi_anonymity_set", "0"
        end

        test "cookie and anonymity_set granted with no existing visit" do
          view = build :view, visit: nil
          skadi._attach(view: view)

          skadi.consent(cookie: true, anonymity_set: true)

          refute_nil view.visit
          assert_match Skadi::CookieManager::UUID_REGEX, view.visit.tracking_token
          assert view.visit.cookies_enabled
        end
      end
    end
  end
end
