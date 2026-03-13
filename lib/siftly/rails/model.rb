# frozen_string_literal: true

require "active_support/concern"
require "active_support/core_ext/class/attribute"

module Siftly
  module Rails
    module Model
      extend ActiveSupport::Concern

      DEFAULT_ERROR_MESSAGE = "was flagged as spam"
      CHECK_OPTION_KEYS = %i[
        filters
        filter_overrides
        aggregator
        threshold
        failure_mode
        instrumenter
        context
      ].freeze

      included do
        class_attribute :siftly_attribute_checks, instance_accessor: false, default: []
        before_validation :reset_siftly_spam_tracking
      end

      class_methods do
        def siftly_check(*attributes, **options)
          raise ArgumentError, "siftly_check requires at least one attribute" if attributes.empty?

          checks = attributes.map { |attribute| AttributeCheck.new(attribute, options) }
          self.siftly_attribute_checks = siftly_attribute_checks + checks

          validate(**checks.first.callback_options) do
            checks.each { |check| run_siftly_check(check) }
          end
        end
      end

      def siftly_spam?
        siftly_spam_attributes.any?
      end

      def siftly_results
        current_siftly_results.dup
      end

      def siftly_result_for(attribute)
        current_siftly_results[attribute.to_sym]
      end

      def siftly_spam_attributes
        siftly_spam_results.keys
      end

      def siftly_spam_results
        current_siftly_results.each_with_object({}) do |(attribute, result), spam_results|
          spam_results[attribute] = result if result.spam?
        end
      end

      def siftly_spam_result_for(attribute)
        siftly_spam_results[attribute.to_sym]
      end

      private

      def current_siftly_results
        @siftly_results ||= {}
      end

      def reset_siftly_spam_tracking
        @siftly_results = {}
      end

      def run_siftly_check(check)
        return if skip_siftly_check?(check)

        result = Siftly.check(**build_siftly_arguments(check))
        current_siftly_results[check.attribute] = result

        add_siftly_error(check) if result.spam?
      end

      def skip_siftly_check?(check)
        value = public_send(check.attribute)

        return true if truthy_option?(check, :allow_nil) && value.nil?
        return true if truthy_option?(check, :allow_blank) && blank_value?(value)

        false
      end

      def build_siftly_arguments(check)
        arguments = {
          value: public_send(check.attribute),
          attribute: check.attribute,
          record: self,
          context: resolve_check_option(check, :context) || {},
          filter_overrides: resolve_check_option(check, :filter_overrides) || {}
        }

        CHECK_OPTION_KEYS.each do |key|
          next if %i[context filter_overrides].include?(key)

          value = resolve_check_option(check, key)
          arguments[key] = value unless value.nil?
        end

        arguments
      end

      def add_siftly_error(check)
        options = {}
        strict = resolve_check_option(check, :strict)
        options[:strict] = strict unless strict.nil?

        errors.add(check.attribute, resolve_check_option(check, :message) || DEFAULT_ERROR_MESSAGE, **options)
      end

      def truthy_option?(check, key)
        !!resolve_check_option(check, key)
      end

      def resolve_check_option(check, key)
        value = check.siftly_options[key]
        return value unless value.respond_to?(:call)

        case value.arity
        when 0
          instance_exec(&value)
        when 1
          instance_exec(check.attribute, &value)
        else
          instance_exec(check.attribute, self, &value)
        end
      end

      def blank_value?(value)
        return true if value.nil?
        return value.blank? if value.respond_to?(:blank?)
        return value.empty? if value.respond_to?(:empty?)

        false
      end
    end
  end
end
