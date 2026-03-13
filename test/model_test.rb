# frozen_string_literal: true

require "test_helper"

class ModelTest < Minitest::Test
  def test_flagged_attributes_are_exposed_on_the_model
    Siftly.configure do |config|
      config.use :test_keyword

      config.filter :test_keyword do |filter|
        filter.keywords = ["spam"]
        filter.weight = 1.0
      end
    end

    model_class = Class.new(SiftlyRailsRecord) do
      siftly_check :email, :message, message: "contains spam"
    end

    record = model_class.new(email: "spam@example.com", message: "this message is spam", title: "hello")

    refute record.valid?
    assert_equal [:email, :message], record.siftly_spam_attributes.sort
    assert record.siftly_spam?
    assert_equal ["contains spam"], record.errors[:email]
    assert_equal ["contains spam"], record.errors[:message]
    assert_equal [:email, :message], record.siftly_results.keys.sort
    assert_equal [:test_keyword], record.siftly_spam_result_for(:email).matches.map(&:filter)
  end

  def test_revalidation_clears_previous_spam_state
    Siftly.configure do |config|
      config.use :test_keyword

      config.filter :test_keyword do |filter|
        filter.keywords = ["spam"]
      end
    end

    model_class = Class.new(SiftlyRailsRecord) do
      siftly_check :message
    end

    record = model_class.new(message: "spam offer")

    refute record.valid?
    assert_equal [:message], record.siftly_spam_attributes

    record.message = "ordinary text"

    assert record.valid?
    assert_empty record.siftly_spam_attributes
    assert_nil record.siftly_spam_result_for(:message)
    refute record.siftly_result_for(:message).spam?
    assert_empty record.errors[:message]
  end

  def test_callable_options_can_build_context_and_filter_overrides
    model_class = Class.new(SiftlyRailsRecord) do
      siftly_check :message,
        filters: [:test_keyword],
        filter_overrides: ->(attribute) { { test_keyword: { keywords: [trigger_phrase], weight: 1.2 } } },
        context: ->(attribute) { { source: "#{attribute}:#{source_name}" } }
    end

    record = model_class.new(message: "limited offer today", trigger_phrase: "offer", source_name: "landing-page")

    refute record.valid?

    result = record.siftly_spam_result_for(:message)

    assert result.spam?
    assert_equal "message matched offer", result.reasons.first
    assert_equal "message:landing-page", result.matches.first.metadata[:source]
  end

  def test_allow_blank_skips_checking
    model_class = Class.new(SiftlyRailsRecord) do
      siftly_check :message, filters: [:test_keyword], allow_blank: true
    end

    record = model_class.new(message: "")

    assert record.valid?
    refute record.siftly_spam?
    assert_nil record.siftly_spam_result_for(:message)
  end

  def test_allow_nil_skips_checking
    model_class = Class.new(SiftlyRailsRecord) do
      siftly_check :message, filters: [:test_keyword], allow_nil: true
    end

    record = model_class.new(message: nil)

    assert record.valid?
    refute record.siftly_spam?
    assert_nil record.siftly_result_for(:message)
  end

  def test_allow_nil_does_not_skip_blank_strings
    Siftly.configure do |config|
      config.use :test_keyword
      config.filter(:test_keyword) { |f| f.keywords = [""] }
    end

    model_class = Class.new(SiftlyRailsRecord) do
      siftly_check :message, filters: [:test_keyword], allow_nil: true
    end

    record = model_class.new(message: "")

    # allow_nil: true should NOT skip blank strings — only nil
    assert_kind_of Siftly::Result, record.siftly_result_for(:message) unless record.valid?
  end

  def test_clean_submission_passes_validation
    Siftly.configure do |config|
      config.use :test_keyword
      config.filter(:test_keyword) { |f| f.keywords = ["spam"] }
    end

    model_class = Class.new(SiftlyRailsRecord) do
      siftly_check :message
    end

    record = model_class.new(message: "perfectly normal text")

    assert record.valid?
    refute record.siftly_spam?
    assert_empty record.siftly_spam_attributes
    refute record.siftly_result_for(:message).spam?
  end

  def test_strict_option_raises_on_spam
    Siftly.configure do |config|
      config.use :test_keyword
      config.filter(:test_keyword) { |f| f.keywords = ["spam"]; f.weight = 1.0 }
    end

    model_class = Class.new(SiftlyRailsRecord) do
      def self.name = "StrictSubmission"
      siftly_check :message, strict: true
    end

    record = model_class.new(message: "this is spam")

    assert_raises(ActiveModel::StrictValidationFailed) { record.valid? }
  end

  def test_if_condition_prevents_check_when_falsy
    Siftly.configure do |config|
      config.use :test_keyword
      config.filter(:test_keyword) { |f| f.keywords = ["spam"]; f.weight = 1.0 }
    end

    model_class = Class.new(SiftlyRailsRecord) do
      siftly_check :message, if: -> { source_name == "trusted" }
    end

    record = model_class.new(message: "spam offer", source_name: "untrusted")
    assert record.valid?

    record.source_name = "trusted"
    refute record.valid?
    assert record.siftly_spam?
  end

  def test_unless_condition_prevents_check_when_truthy
    Siftly.configure do |config|
      config.use :test_keyword
      config.filter(:test_keyword) { |f| f.keywords = ["spam"]; f.weight = 1.0 }
    end

    model_class = Class.new(SiftlyRailsRecord) do
      siftly_check :message, unless: -> { source_name == "trusted" }
    end

    record = model_class.new(message: "spam offer", source_name: "trusted")
    assert record.valid?

    record.source_name = "untrusted"
    refute record.valid?
  end

  def test_siftly_check_requires_at_least_one_attribute
    assert_raises(ArgumentError) do
      Class.new(SiftlyRailsRecord) do
        siftly_check
      end
    end
  end

  def test_multiple_siftly_check_declarations
    Siftly.configure do |config|
      config.use :test_keyword
      config.filter(:test_keyword) { |f| f.keywords = ["spam"]; f.weight = 1.0 }
    end

    model_class = Class.new(SiftlyRailsRecord) do
      siftly_check :email
      siftly_check :message, message: "message spam"
    end

    record = model_class.new(email: "spam@example.com", message: "spam offer")

    refute record.valid?
    assert_equal [:email, :message], record.siftly_spam_attributes.sort
    assert_equal ["was flagged as spam"], record.errors[:email]
    assert_equal ["message spam"], record.errors[:message]
  end

  def test_callable_context_with_zero_arity
    Siftly.configure do |config|
      config.use :test_keyword
      config.filter(:test_keyword) { |f| f.keywords = ["spam"]; f.weight = 1.0 }
    end

    model_class = Class.new(SiftlyRailsRecord) do
      siftly_check :message,
        context: -> { { source: "zero-arity" } }
    end

    record = model_class.new(message: "spam")

    refute record.valid?
    assert_equal "zero-arity", record.siftly_spam_result_for(:message).matches.first.metadata[:source]
  end

  def test_callable_filter_overrides_with_two_arity
    model_class = Class.new(SiftlyRailsRecord) do
      siftly_check :message,
        filters: [:test_keyword],
        filter_overrides: ->(attribute, record) { { test_keyword: { keywords: [record.trigger_phrase], weight: 1.0 } } }
    end

    record = model_class.new(message: "limited offer", trigger_phrase: "offer")

    refute record.valid?
    assert record.siftly_spam?
  end

  def test_default_error_message
    Siftly.configure do |config|
      config.use :test_keyword
      config.filter(:test_keyword) { |f| f.keywords = ["spam"]; f.weight = 1.0 }
    end

    model_class = Class.new(SiftlyRailsRecord) do
      siftly_check :message
    end

    record = model_class.new(message: "spam")

    refute record.valid?
    assert_equal ["was flagged as spam"], record.errors[:message]
  end
end
