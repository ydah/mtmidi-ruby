# frozen_string_literal: true

module Rtmidi
  class Error < StandardError
    attr_reader :type

    def initialize(message = "RtMidi error", type: :unspecified)
      @type = type.to_sym
      super(message)
    end
  end

  class NoDevicesError < Error; end
  class InvalidPortError < Error; end
  class DriverError < Error; end
  class MemoryError < Error; end
  class InvalidUseError < Error; end

  ERROR_MAP = {
    no_devices_found: NoDevicesError,
    invalid_device: InvalidPortError,
    memory_error: MemoryError,
    invalid_parameter: ArgumentError,
    invalid_use: InvalidUseError,
    driver_error: DriverError,
    system_error: Error,
    thread_error: Error,
    warning: nil,
    debug_warning: nil,
    unspecified: Error
  }.freeze

  WARNING_TYPES = %i[warning debug_warning].freeze

  class << self
    def warning_type?(type)
      WARNING_TYPES.include?(type.to_sym)
    end

    def error_class_for(type)
      ERROR_MAP.fetch(type.to_sym, Error)
    end

    def error_for(type, message)
      klass = error_class_for(type)
      return Error.new(message, type: type) if klass.nil?
      return klass.new(message) unless klass <= Error

      klass.new(message, type: type)
    end
  end
end
