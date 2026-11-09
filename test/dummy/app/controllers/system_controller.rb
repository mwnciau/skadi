# Pages used by the system tests. They are served offline so the browser has no external requests.
class SystemController < ApplicationController
  layout "system"

  # Serving turbo.min.js as a script would otherwise be rejected as a cross-origin JavaScript request
  skip_after_action :verify_same_origin_request, only: :turbo_js

  before_action :enable_turbo

  def home
  end

  def other
  end

  def do_not_track
    do_not_track!
  end

  # Renders the tracking script from its route instead of inlining it
  def route_tag
    @skadi_tag_type = :route
    render :home
  end

  def turbo_js
    do_not_track!
    send_file Turbo::Engine.root.join("app/assets/javascripts/turbo.min.js"), type: "text/javascript", disposition: "inline"
  end

  private def enable_turbo
    @use_turbo = params[:use_turbo] == "1"
  end
end
