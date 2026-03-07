# frozen_string_literal: true

require "ffi"

module Rtmidi
  module Native
    extend FFI::Library

    LOAD_ERROR_MESSAGE = <<~MSG.freeze
      librtmidi が見つかりません。
      macOS:         brew install rtmidi
      Ubuntu/Debian: sudo apt install librtmidi-dev
      環境変数 RTMIDI_LIB_PATH でパスを指定することもできます。
    MSG

    DEFAULT_LIBRARIES = [
      "rtmidi",
      "librtmidi",
      "librtmidi.so.7",
      "librtmidi.so",
      "librtmidi.dylib",
      "/opt/homebrew/lib/librtmidi.dylib",
      "/usr/local/lib/librtmidi.dylib",
      "rtmidi.dll",
      "librtmidi.dll"
    ].freeze

    class Wrapper < FFI::Struct
      layout :ptr, :pointer,
             :data, :pointer,
             :ok, :bool,
             :msg, :pointer
    end

    enum :rtmidi_api, [
      :unspecified, 0,
      :macosx_core, 1,
      :linux_alsa, 2,
      :unix_jack, 3,
      :windows_mm, 4,
      :rtmidi_dummy, 5,
      :web_midi_api, 6,
      :windows_uwp, 7,
      :android_amidi, 8,
      :num_apis, 9
    ]

    enum :rtmidi_error_type, [
      :warning, 0,
      :debug_warning, 1,
      :unspecified, 2,
      :no_devices_found, 3,
      :invalid_device, 4,
      :memory_error, 5,
      :invalid_parameter, 6,
      :invalid_use, 7,
      :driver_error, 8,
      :system_error, 9,
      :thread_error, 10
    ]

    callback :rtmidi_c_callback, [:double, :pointer, :size_t, :pointer], :void
    callback :rtmidi_error_c_callback, [:rtmidi_error_type, :string, :pointer], :void

    FUNCTION_SIGNATURES = {
      rtmidi_get_version: [[], :string],
      rtmidi_get_compiled_api: [[:pointer, :uint], :int],
      rtmidi_api_name: [[:rtmidi_api], :string],
      rtmidi_api_display_name: [[:rtmidi_api], :string],
      rtmidi_compiled_api_by_name: [[:string], :rtmidi_api],
      rtmidi_open_port: [[:pointer, :uint, :string], :void],
      rtmidi_open_virtual_port: [[:pointer, :string], :void],
      rtmidi_close_port: [[:pointer], :void],
      rtmidi_get_port_count: [[:pointer], :uint],
      rtmidi_get_port_name: [[:pointer, :uint, :pointer, :pointer], :int],
      rtmidi_set_error_callback: [[:pointer, :rtmidi_error_c_callback, :pointer], :void],
      rtmidi_in_create_default: [[], :pointer],
      rtmidi_in_create: [[:rtmidi_api, :string, :uint], :pointer],
      rtmidi_in_free: [[:pointer], :void],
      rtmidi_in_get_current_api: [[:pointer], :rtmidi_api],
      rtmidi_in_set_callback: [[:pointer, :rtmidi_c_callback, :pointer], :void],
      rtmidi_in_cancel_callback: [[:pointer], :void],
      rtmidi_in_ignore_types: [[:pointer, :bool, :bool, :bool], :void],
      rtmidi_in_get_message: [[:pointer, :pointer, :pointer], :double],
      rtmidi_out_create_default: [[], :pointer],
      rtmidi_out_create: [[:rtmidi_api, :string], :pointer],
      rtmidi_out_free: [[:pointer], :void],
      rtmidi_out_get_current_api: [[:pointer], :rtmidi_api],
      rtmidi_out_send_message: [[:pointer, :pointer, :int], :int]
    }.freeze

    OPTIONAL_FUNCTIONS = [
      :rtmidi_set_error_callback
    ].freeze

    @loaded = false
    @load_error = nil
    @available_functions = [].freeze

    class << self
      def loaded?
        @loaded
      end

      def ensure_loaded!
        return if loaded?

        raise @load_error || LoadError, LOAD_ERROR_MESSAGE
      end

      def read_size_t(pointer)
        if FFI::Platform::ADDRESS_SIZE == 64
          pointer.get_uint64(0)
        else
          pointer.get_uint32(0)
        end
      end

      def write_size_t(pointer, value)
        if FFI::Platform::ADDRESS_SIZE == 64
          pointer.put_uint64(0, value)
        else
          pointer.put_uint32(0, value)
        end
      end

      def check_error(device_ptr)
        ensure_loaded!
        return if device_ptr.nil? || device_ptr.null?

        wrapper = Wrapper.new(device_ptr)
        return if wrapper[:ok]

        msg_ptr = wrapper[:msg]
        message = msg_ptr.nil? || msg_ptr.null? ? "Unknown RtMidi error" : msg_ptr.read_string
        raise Rtmidi::Error, message
      end

      def function_available?(name)
        @available_functions.include?(name.to_sym)
      end

      private

      def library_candidates
        candidates = []
        lib_path = ENV["RTMIDI_LIB_PATH"]
        candidates << lib_path unless lib_path.nil? || lib_path.empty?
        candidates.concat(DEFAULT_LIBRARIES)
        candidates.uniq
      end

      def load_error_with_original(error)
        LoadError.new("#{LOAD_ERROR_MESSAGE}\nOriginal error: #{error.message}")
      end
    end

    begin
      ffi_lib(library_candidates)
      @loaded = true
    rescue LoadError => e
      @loaded = false
      @load_error = load_error_with_original(e)
    end

    if @loaded
      begin
        available_functions = []

        FUNCTION_SIGNATURES.each do |name, signature|
          attach_function(name, signature[0], signature[1])
          available_functions << name
        rescue FFI::NotFoundError => e
          raise e unless OPTIONAL_FUNCTIONS.include?(name)
        end

        @available_functions = available_functions.freeze
        (OPTIONAL_FUNCTIONS - available_functions).each do |name|
          define_singleton_method(name) do |*_args|
            raise NotImplementedError, "RtMidi function #{name} is not available in the loaded librtmidi"
          end
        end
      rescue FFI::NotFoundError => e
        @loaded = false
        @available_functions = [].freeze
        @load_error = load_error_with_original(e)
      end
    end

    unless @loaded
      FUNCTION_SIGNATURES.each_key do |name|
        define_singleton_method(name) do |*_args|
          ensure_loaded!
        end
      end
    end
  end
end
