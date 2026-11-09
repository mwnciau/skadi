module Skadi
  module ApplicationHelper
    class InvalidSkadiTagType < StandardError; end

    mattr_accessor :skadi_script_src
    mattr_accessor :skadi_visit_script_src

    def skadi_tag(type = :inline)
      return if skadi.do_not_track? || skadi.view.nil?

      script_tag = case type
        when :route
          skadi_script = content_tag("script", "", {
            src: Skadi::Engine.routes.url_helpers.tracking_script_path(v: Skadi::VERSION),
            nonce: content_security_policy_nonce,
          })

          if skadi.new_visit?
            skadi_visit_script = content_tag("script", "", {
              src: Skadi::Engine.routes.url_helpers.visit_tracking_script_path(v: Skadi::VERSION),
              nonce: content_security_policy_nonce,
            })
          end

          skadi_script + skadi_visit_script
        when :inline
          self.skadi_script_src ||= Engine.root.join("app", "assets", "builds", "skadi.js").read.html_safe

          skadi_script = content_tag(
            "script",
            skadi_script_src,
            nonce: content_security_policy_nonce,
          )

          if skadi.new_visit?
            self.skadi_visit_script_src ||= Engine.root.join("app", "assets", "builds", "skadiVisit.js").read.html_safe
            skadi_visit_script = content_tag(
              "script",
              skadi_visit_script_src,
              nonce: content_security_policy_nonce,
            )
          end

          skadi_script + skadi_visit_script
        else
          raise InvalidSkadiTagType.new("Invalid type given to skadi_tag. Expecting :route, :inline, but got :#{type}.")
      end

      meta_tag = tag.meta(name: "skadi", data: {
        uri: request.route_uri_pattern&.delete_suffix("(.:format)"),
        endpoint: Skadi::Engine.routes.url_helpers.tracking_endpoint_path,
        view: skadi.view.token,
      })

      return meta_tag + script_tag
    end
  end
end
