module Skadi
  class Engine < ::Rails::Engine
    isolate_namespace Skadi

    initializer "skadi.model_hooks" do
      ActiveSupport.on_load(:skadi_application_record) do
        if Skadi.configuration.database
          connects_to database: { writing: Skadi.configuration.database }
        end
      end

      ActiveSupport.on_load(:skadi_dashboard_record) do
        if Skadi.configuration.dashboard_database
          connects_to database: { writing: Skadi.configuration.dashboard_database }
        end
      end

      ActiveSupport.on_load(:skadi_visit) do
        if Skadi.configuration.user_model
          belongs_to :user, class_name: Skadi.configuration.user_model.to_s, optional: true
        end
      end
    end

    config.after_initialize do
      # Validate the configuration and output any errors to the Rails log
      Skadi.configuration.validate!

      validate_cache_store!
      validate_dashboard_sql_connection!
    end

    def self.validate_dashboard_sql_connection!
      return if Skadi.configuration.dashboard_dangerously_use_sql_controller_method.nil?
      return unless Skadi.configuration.dashboard_database.nil?

      # Developers commonly use SQL locally without a separate database user
      return if Rails.env.local?

      Rails.logger.warn("Skadi: dashboard SQL is enabled but no dashboard_database is configured. User-supplied SQL will run with the application's database user; see the README to restrict it to a read-only user.")
    end

    def self.validate_cache_store!
      # Only the anonymity sets uses the cache
      return unless Skadi.configuration.use_anonymity_sets

      # A different cache store is common for development and testing
      return if Rails.env.local?

      if Rails.cache.is_a?(ActiveSupport::Cache::NullStore)
        Rails.logger.warn("Skadi: anonymity sets are enabled but Rails.cache is a ActiveSupport::Cache::NullStore. The pepper won't be saved so anonymity sets have been disabled.")

        Skadi.configuration.use_anonymity_sets = false
      end

      if Rails.cache.is_a?(ActiveSupport::Cache::MemoryStore)
        Rails.logger.warn("Skadi: anonymity sets are enabled but Rails.cache is a ActiveSupport::Cache::MemoryStore. If Rails is running across multiple processes or servers, the pepper won't be shared across processes, breaking anonymity-set grouping. Use a shared store (SolidCache/Redis/Memcached).")
      end
    end
  end
end
