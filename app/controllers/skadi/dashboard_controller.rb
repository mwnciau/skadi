module Skadi
  class DashboardController < ::ApplicationController
    layout false

    do_not_track! if defined?(do_not_track!)

    before_action :forbidden!, only: %i[index show], unless: :can_view
    before_action -> { head :forbidden }, except: %i[index show], unless: :can_view

    before_action :set_dashboard, only: %i[show data update destroy]
    before_action :set_dashboard_permissions, only: %i[show data update destroy]

    def index
      dashboards = Skadi::Dashboard.order(:name).to_a

      render :index, locals: { dashboards:, can_edit: }
    end

    def show
      render :show, locals: {
        dashboard: @dashboard,
        dashboard_configuration: @dashboard.configuration,
        dataset_schema: Skadi::Schema.frontend_schema,
        can_edit: can_edit,
        can_dangerously_use_sql: can_dangerously_use_sql,
      }
    end

    def data
      # slice before permit so host apps that raise on unpermitted parameters don't reject the other keys in the request
      query_filters = params.slice(:date_from, :date_to, :page).permit(:date_from, :date_to, :page)

      if can_edit && params[:configuration].present?
        return custom_chart_data(query_filters)
      end

      unless params[:chart_id].present?
        return render json: { error: "The chart_id parameter must be specified" }, status: :unprocessable_content
      end

      return render json: @dashboard.chart_data(params[:chart_id], query_filters.to_h)
    rescue ActiveRecord::StatementInvalid => e
      message = can_dangerously_use_sql ? e.message : "Something went wrong fetching the data. Please contact a site admin."
      render json: { error: message }, status: :unprocessable_content
    rescue ActiveRecord::ReadOnlyError
      render json: { error: "Dashboard queries are read only." }, status: :unprocessable_content
    rescue Skadi::Dashboard::Error => e
      render json: { error: e.message }, status: :unprocessable_content
    end

    def update
      return head :forbidden unless can_edit

      expected_updated_at = parse_timestamp(params[:updated_at])
      if expected_updated_at.nil?
        return render json: { error: "The updated_at parameter must be a valid timestamp" }, status: :unprocessable_content
      end

      # Locking reloads the dashboard so the timestamp check and save can't interleave with another editor's save
      @dashboard.with_lock do
        if @dashboard.updated_at_timestamp != Skadi::Dashboard.timestamp(expected_updated_at)
          render json: {
            error: "This dashboard has been changed by someone else since it was loaded.",
            updated_at: @dashboard.updated_at_timestamp,
          }, status: :conflict
          next
        end

        @dashboard.assign_attributes(params.slice(:name, :description).permit(:name, :description))
        # The dashboard validator will strongly check the structure of :configuration
        @dashboard.configuration = params.to_unsafe_h[:configuration]

        if @dashboard.save
          render json: { updated_at: @dashboard.updated_at_timestamp }
        else
          render json: { error: "Dashboard validation failed. #{@dashboard.errors.full_messages.join("\n")}" }, status: :unprocessable_content
        end
      end
    end

    def create
      return head :forbidden unless can_edit

      dashboard = Skadi::Dashboard.create!(name: "New dashboard", configuration: Skadi::Dashboard.blank_configuration)

      redirect_to dashboard_path(dashboard)
    end

    def destroy
      return head :forbidden unless can_edit

      @dashboard.destroy!

      head :ok
    end

    private def custom_chart_data(query_filters)
      # The dashboard validator will strongly check the structure of :configuration
      chart_configuration = params[:configuration].to_unsafe_h

      # Temporarily add the chart to the current dashboard so we can validate it, ensuring it's in the right format and that no illegal SQL has been added.
      chart_configuration["id"] = "temporary-chart"
      @dashboard.configuration[0]["children"] << chart_configuration

      unless @dashboard.valid?
        return render json: { error: "Invalid chart configuration:\n#{@dashboard.errors.full_messages.join("\n")}" }, status: :unprocessable_content
      end

      return render json: @dashboard.chart_data("temporary-chart", query_filters.to_h)
    end

    private def set_dashboard
      @dashboard = Skadi::Dashboard.find(params[:id])
    end

    private def parse_timestamp(value)
      return nil unless value.is_a?(String)

      return Time.iso8601(value)
    rescue ArgumentError
      return nil
    end

    # Responds to a user who cannot view the dashboard, using the configured method (e.g. a redirect to a login page) when there is one
    private def forbidden!
      forbidden_method = Skadi.configuration.dashboard_forbidden_method
      if forbidden_method.present? && respond_to?(forbidden_method, true)
        send(forbidden_method)

        return if performed?
      end

      head :forbidden
    end

    private def set_dashboard_permissions
      @dashboard.can_dangerously_use_sql = can_dangerously_use_sql
    end

    private def can_view
      return @can_view if defined?(@can_view)

      return false if Skadi.configuration.dashboard_view_controller_method.nil?
      return false unless respond_to?(Skadi.configuration.dashboard_view_controller_method, true)

      return @can_view = send(Skadi.configuration.dashboard_view_controller_method)
    end

    private def can_edit
      return @can_edit if defined?(@can_edit)

      return false if Skadi.configuration.dashboard_edit_controller_method.nil?
      return false unless respond_to?(Skadi.configuration.dashboard_edit_controller_method, true)

      return @can_edit = send(Skadi.configuration.dashboard_edit_controller_method)
    end

    private def can_dangerously_use_sql
      return @can_dangerously_use_sql if defined?(@can_dangerously_use_sql)

      return false if Skadi.configuration.dashboard_dangerously_use_sql_controller_method.nil?
      return false unless respond_to?(Skadi.configuration.dashboard_dangerously_use_sql_controller_method, true)

      return @can_dangerously_use_sql = send(Skadi.configuration.dashboard_dangerously_use_sql_controller_method)
    end
  end
end
