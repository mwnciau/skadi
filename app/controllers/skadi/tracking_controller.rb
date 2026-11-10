module Skadi
  class TrackingController < ActionController::API
    include ActionController::Cookies

    # Disables the automatic wrapping of JSON parameters into a "tracking" hash
    wrap_parameters false

    prepend_before_action :limit_payload_size!

    # The configuration is read once, when this class is loaded, so the rate limit must be set in an initializer
    if (rate_limit_to = Skadi.configuration.tracking_rate_limit)
      rate_limit to: rate_limit_to, within: Skadi.configuration.tracking_rate_limit_period, with: -> { head :too_many_requests }
    end

    before_action :set_params
    before_action :set_view

    def track
      if @params["user"].is_a?(String)
        user_id = Rails.application.message_verifier(:skadi).verified(@params["user"], purpose: :consent)
      end
      handle_consent @params["consent"], user_id

      return head :no_content unless skadi.view

      if @params["exit_page"].present? && @params["exit_page"].is_a?(String)
        @view.exit_page = Skadi::Url.redact_and_normalise_url(@params["exit_page"], request: request)
      end

      if @params["events"].present? && @params["events"].is_a?(Array)
        handle_events @params["events"]
      end

      if @params["demographics"].present? && @params["demographics"].is_a?(Array)
        handle_demographics @params["demographics"]
      end

      @view.verified = true
      @view.visit.verified = true if @view.visit

      skadi._persist

      head :no_content
    end

    private def skadi
      # Disable bot protection, since that will have been done when the visit/view was created
      @_skadi ||= Skadi::ControllerDelegate.new(self, bot_protection: false)
    end

    private def set_params
      @params = request.request_parameters
    end

    private def set_view
      # Check that the view token is a valid UUID
      unless @params["view"].is_a?(String) && @params["view"].length == 36
        return
      end

      @view = Skadi::View.includes(:visit).find_by(view_token: @params["view"])

      return unless @view

      return unless @view.created_at > Time.current - Skadi.configuration.visit_duration

      # We're not using _prepare to generate the view/visit, so we have to set them manually
      skadi._attach(view: @view, visit: @view.visit)
    end

    private def handle_consent(consent, user_id = nil)
      return unless consent.is_a?(Hash)

      skadi.consent(
        anonymity_set: consent["anonymity_set"],
        cookie: consent["cookie"],
        user: consent["user"],
        user_id:,
      )
    end

    private def handle_events(events)
      events.each do |event|
        next unless event.is_a?(Hash)
        next unless event["name"].is_a?(String) && event["name"].present?
        next unless event["properties"].is_a?(Hash)

        skadi.event(event["name"], event["properties"], sensitive: event["sensitive"] == true)
      end
    end

    private def handle_demographics(demographics)
      demographics.each do |demographic|
        next unless demographic.is_a?(Hash)
        next unless demographic["name"].is_a?(String) && demographic["name"].present?
        next unless demographic["value"].is_a?(String) && demographic["value"].present?
        next unless demographic["uri"].nil? || demographic["uri"].is_a?(String)

        skadi.demographic(demographic["name"], demographic["value"], action_specific: true, uri: demographic["uri"] || "")
      end
    end

    def limit_payload_size!
      if request.content_length && request.content_length > Skadi.configuration.max_tracking_payload_size
        render json: { error: "Payload too large" }, status: :content_too_large
      end
    end
  end
end
