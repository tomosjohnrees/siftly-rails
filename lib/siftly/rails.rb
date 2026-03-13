# frozen_string_literal: true

require "siftly"
require "active_support/lazy_load_hooks"
require_relative "rails/version"
require_relative "rails/attribute_check"
require_relative "rails/model"

ActiveSupport.on_load(:active_record) do
  include Siftly::Rails::Model
end
