source "https://rubygems.org"

gemspec

# Development only dependencies

# Pick the Rails version with RAILS_VERSION=7.2|8.0|8.1; defaults to Rails edge
case ENV.fetch("RAILS_VERSION", "edge")
  when "edge"
    gem "rails", github: "rails/rails"
  else
    gem "rails", "~> #{ENV["RAILS_VERSION"]}.0"

    # json 3.0 removed the quirks_mode argument that released Rails versions still pass
    gem "json", "< 3"
end
