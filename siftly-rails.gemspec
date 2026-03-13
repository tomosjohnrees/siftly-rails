# frozen_string_literal: true

require_relative "lib/siftly/rails/version"

Gem::Specification.new do |spec|
  spec.name = "siftly-rails"
  spec.version = Siftly::Rails::VERSION
  spec.authors = ["Tomos Rees"]

  spec.summary = "Active Record integration for the Siftly spam filtering core."
  spec.description = "Siftly::Rails lets Rails applications validate model attributes with Siftly and inspect flagged attributes through the model instance."
  spec.homepage = "https://github.com/tomosjohnrees/siftly-rails"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.2"

  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/main/CHANGELOG.md"

  spec.files = Dir.glob("{lib,test}/**/*") + %w[CHANGELOG.md Gemfile LICENSE README.md Rakefile siftly-rails.gemspec]
  spec.require_paths = ["lib"]

  spec.add_dependency "activerecord", ">= 7.1"
  spec.add_dependency "activesupport", ">= 7.1"
  spec.add_dependency "siftly", "~> 0.1.0"

  spec.add_development_dependency "minitest", "= 6.0.2"
  spec.add_development_dependency "rake", "~> 13.0"
  spec.add_development_dependency "sqlite3", "~> 2.0"
end
