require "integration/test_case"

module Skadi::Integration
  class DummyView
    include Skadi::ApplicationHelper
    include ::ActionView::Helpers::TagHelper

    attr_accessor :request, :skadi, :content_security_policy_nonce
  end

  class DummySkadi
    attr_accessor :visit, :view, :new_visit, :do_not_track

    def initialize(visit, view)
      @visit = visit
      @view = view
      @new_visit = false
      @do_not_track = false
    end

    def new_visit? = @new_visit
    def do_not_track? = @do_not_track
  end

  class ApplicationHelperTest < TestCase
    def setup
      @dummy = DummyView.new

      @visit = create(:visit)
      @view = create(:view, visit: @visit)

      @dummy.request = ActionDispatch::Request.new("HTTP_HOST" => "example.com")
      @dummy.skadi = DummySkadi.new(@visit, @view)
      @dummy.content_security_policy_nonce = "12345-this-is-a-nonce"
    end

    private def skadi_tag(*args, **kwargs)
      @dummy.skadi_tag(*args, **kwargs)
    end

    private def generic_tests(tag_src)
      meta, tag = Nokogiri::HTML.fragment(tag_src).children
      meta_attributes = meta.attributes.transform_values(&:value)

      assert_equal "meta", meta.name
      assert_equal "skadi", meta_attributes["name"]
      assert_equal "/skadi/", meta_attributes["data-endpoint"]
      assert_equal @view.token, meta_attributes["data-view"]

      assert_equal "script", tag.name
      assert_equal "12345-this-is-a-nonce", tag.attributes["nonce"].value

      tag
    end

    test "default renders inline" do
      tag = generic_tests skadi_tag

      # The script content should be about 1-2KB
      assert tag.inner_html.length > 1_024
      assert tag.inner_html.length < 2_048
    end

    test "inline rendering of tag" do
      tag = generic_tests skadi_tag(:inline)

      assert_match "navigator.sendBeacon", tag.inner_html

      # The script content should be about 1-2KB
      assert tag.inner_html.length > 1_024
      assert tag.inner_html.length < 2_048
    end

    test "route rendering of tag" do
      tag = generic_tests skadi_tag(:route)

      assert_equal 0, tag.inner_html.length
      assert_equal "/skadi/skadi.js?v=#{Skadi::VERSION}", tag.attributes["src"].value
    end

    test "meta tag flags new visits" do
      refute_match "data-visit", skadi_tag

      @dummy.skadi.new_visit = true

      meta = Nokogiri::HTML.fragment(skadi_tag).children.first

      assert_equal "1", meta.attributes["data-visit"].value
    end

    test "invalid type" do
      assert_raises Skadi::ApplicationHelper::InvalidSkadiTagType do
        skadi_tag(:invalid)
      end
    end

    test "do no track" do
      @dummy.skadi.visit = nil
      @dummy.skadi.view = nil
      @dummy.skadi.new_visit = false
      @dummy.skadi.do_not_track = true

      result = skadi_tag(:route)

      assert_nil result
    end
  end
end
