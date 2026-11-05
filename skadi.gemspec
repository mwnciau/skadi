require_relative "lib/skadi/version"

Gem::Specification.new do |s|
  s.name = "skadi"
  s.version = Skadi::VERSION
  s.summary = "First-party, privacy-by-default analytics and dashboard for Rails."
  s.description = "Skadi adds flexible and lightweight first-party analytics and a dashboard to your Rails app. Track page views and events, perform A/B testing and more, giving you all the information you need to improve your website."
  s.authors = [ "Simon J" ]
  s.email = "2857218+mwnciau@users.noreply.github.com"

  app_files = `git ls-files -z`.split("\x0").reject do |f|
    !f.match(%r{^(app/assets|app/controllers|app/helpers|app/models|app/views|config|lib)/})
  end
  s.files = [
    "CHANGELOG.md",
    "LICENSE.md",
    "README.md",
    *app_files,
  ]
  s.require_paths = [ "lib" ]
  s.homepage = "https://rubygems.org/gems/skadi"
  s.metadata = {
    "source_code_uri" => "https://github.com/mwnciau/skadi",
    "changelog_uri" => "https://github.com/mwnciau/skadi/blob/main/CHANGELOG.md",
    "documentation_uri" => "https://github.com/mwnciau/skadi",
    "bug_tracker_uri" => "https://github.com/mwnciau/skadi/issues",
  }

  s.license = "MIT"
  s.required_ruby_version = ">= 3.3.0"

  s.post_install_message = <<~MSG
    Thanks for installing Skadi!

    To finish setup, run:

        rails generate skadi:install
        rails db:migrate

    See `rails g skadi:install --help` for options (database engine, user id type).
  MSG

  # Rails 7.1 is required for ActionDispatch::Request#route_uri_pattern
  # Rails 7.2 is required for ActionController::RateLimiting::ClassMethods#rate_limit
  s.add_dependency "rails", ">= 7.2"

  # Gems to enhance testing
  s.add_development_dependency "appraisal", "~> 2.0"
  s.add_development_dependency "factory_bot_rails", "~> 6.0"
  # Pinned to 5 because older versions of rails raise an error for minitest 6
  s.add_development_dependency "minitest", "~> 5.0"
  s.add_development_dependency "mocha", "~> 3.0"

  # Gems for system tests
  s.add_development_dependency "capybara", "~> 3.0"
  s.add_development_dependency "cuprite", "~> 0.17"
  s.add_development_dependency "database_cleaner-active_record", "~> 2.0"
  s.add_development_dependency "turbo-rails", "~> 2.0"

  # Gems to enforce coding-standards
  s.add_development_dependency "rubocop-rails-omakase", "~> 1.0"

  # Database gem for the dummy rails app
  s.add_development_dependency "puma", "~> 7.0"
  s.add_development_dependency "sqlite3", "~> 2.0"

  # Gems to test the user agent parser. Uncomment to run the tests
  # s.add_development_dependency "benchmark-ips"
  # s.add_development_dependency "browser"
  # s.add_development_dependency "device_detector"
end
