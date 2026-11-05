module Skadi
  module ApplicationHelper
    class InvalidSkadiTagType < StandardError; end

    mattr_accessor :skadi_script_src

    def skadi_tag(type = :inline)
      return if skadi.do_not_track? || skadi.view.nil?

      meta_data = {
        uri: request.route_uri_pattern,
        endpoint: Skadi::Engine.routes.url_helpers.tracking_endpoint_path,
        view: skadi.view.token,
      }
      meta_data[:visit] = "1" if skadi.new_visit?

      meta_tag = tag.meta(name: "skadi", data: meta_data)

      script_tag = case type
        when :route
          content_tag("script", "", {
            src: Skadi::Engine.routes.url_helpers.tracking_script_path(v: Skadi::VERSION),
            nonce: content_security_policy_nonce,
          })
        when :inline
          self.skadi_script_src ||= Engine.root.join("app", "assets", "builds", "skadi.js").read.html_safe
          content_tag(
            "script",
            skadi_script_src,
            nonce: content_security_policy_nonce,
          )
        else
          raise InvalidSkadiTagType.new("Invalid type given to skadi_tag. Expecting :route, :inline, but got :#{type}.")
      end

      return meta_tag + script_tag
    end
  end
end
