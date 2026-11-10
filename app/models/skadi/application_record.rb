module Skadi
  class ApplicationRecord < ::ActiveRecord::Base
    self.abstract_class = true

    ActiveSupport.run_load_hooks(:skadi_application_record, self)
  end
end
