# frozen_string_literal: true

require "bundler/setup"

$LOAD_PATH.unshift(File.expand_path("../lib", __dir__))

require "minitest/autorun"
require "active_record"
require "sqlite3"
require "siftly"
require "siftly/rails"

ActiveRecord::Base.establish_connection(adapter: "sqlite3", database: ":memory:")
ActiveRecord::Schema.verbose = false

ActiveRecord::Schema.define do
  create_table :submissions, force: true do |table|
    table.string :email
    table.string :title
    table.text :message
    table.string :trigger_phrase
    table.string :source_name
  end
end

class SiftlyRailsTestFilter < Siftly::Filter
  register_as :test_keyword

  def call(value:, attribute: nil, record: nil, context: {})
    keywords = Array(config.fetch(:keywords, []))
    matched_keyword = keywords.find { |keyword| value.to_s.downcase.include?(keyword.downcase) }

    result(
      matched: !matched_keyword.nil?,
      score: matched_keyword ? config.fetch(:weight, 1.0) : 0.0,
      reason: matched_keyword ? "#{attribute} matched #{matched_keyword}" : nil,
      metadata: {
        matched_keyword: matched_keyword,
        source: context[:source],
        record_class: record.class.name
      }
    )
  end
end

class SiftlyRailsRecord < ActiveRecord::Base
  self.abstract_class = true
  self.table_name = "submissions"
end

class Minitest::Test
  def setup
    super
    Siftly.reset_configuration!
    Siftly::Registry.clear
    Siftly::Registry.register(SiftlyRailsTestFilter)
  end
end
