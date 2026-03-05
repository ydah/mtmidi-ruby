# frozen_string_literal: true

module Rtmidi
  module Api
    VALUES = {
      unspecified: 0,
      macosx_core: 1,
      linux_alsa: 2,
      unix_jack: 3,
      windows_mm: 4,
      rtmidi_dummy: 5,
      web_midi_api: 6,
      windows_uwp: 7,
      android_amidi: 8,
      num_apis: 9
    }.freeze

    NUMBERS = VALUES.invert.freeze

    class << self
      def normalize(api)
        case api
        when Symbol
          symbol_for(api)
        when Integer
          symbol_for(api)
        else
          nil
        end || raise(ArgumentError, "unknown API: #{api.inspect}")
      end

      def symbol_for(api)
        return api if api.is_a?(Symbol) && VALUES.key?(api)
        return NUMBERS[api] if api.is_a?(Integer)

        nil
      end
    end
  end

  class << self
    def version
      Native.rtmidi_get_version
    end

    def compiled_apis
      Native.ensure_loaded!

      count = Native.rtmidi_get_compiled_api(nil, 0).to_i
      return [] if count <= 0

      buffer = FFI::MemoryPointer.new(:int, count)
      written = Native.rtmidi_get_compiled_api(buffer, count).to_i
      length = [written, count].min
      return [] if length <= 0

      buffer.read_array_of_int(length).filter_map { |value| Api.symbol_for(value) }
    end

    def api_name(api)
      Native.rtmidi_api_name(Api.normalize(api))
    end

    def api_display_name(api)
      Native.rtmidi_api_display_name(Api.normalize(api))
    end

    def api_by_name(name)
      value = Native.rtmidi_compiled_api_by_name(name.to_s)
      Api.symbol_for(value) || :unspecified
    end
  end
end
