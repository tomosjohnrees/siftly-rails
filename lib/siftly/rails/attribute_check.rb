# frozen_string_literal: true

module Siftly
  module Rails
    class AttributeCheck
      CALLBACK_OPTIONS = %i[if unless on].freeze

      attr_reader :attribute, :options

      def initialize(attribute, options = {})
        @attribute = attribute.to_sym
        @options = options.transform_keys(&:to_sym).freeze
      end

      def callback_options
        select_options(CALLBACK_OPTIONS)
      end

      def siftly_options
        options.reject { |key, _value| CALLBACK_OPTIONS.include?(key) }
      end

      private

      def select_options(keys)
        options.each_with_object({}) do |(key, value), result|
          result[key] = value if keys.include?(key)
        end
      end
    end
  end
end
