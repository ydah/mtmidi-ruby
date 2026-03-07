# frozen_string_literal: true

module SpecSupport
  class NativeStub
    attr_reader :sent_messages, :ignore_types_args

    def initialize(
      ports: ["Port 0", "Port 1"],
      current_api: :macosx_core,
      polled_message: [0x90, 60, 100],
      polled_timestamp: 0.125,
      error_callback_supported: true
    )
      @ports = ports
      @current_api = current_api
      @polled_message = polled_message
      @polled_timestamp = polled_timestamp
      @error_callback_supported = error_callback_supported

      @sent_messages = []
      @ignore_types_args = nil

      @out_handle = FFI::MemoryPointer.new(:char, 1)
      @in_handle = FFI::MemoryPointer.new(:char, 1)

      @message_callback = nil
      @error_callback = nil
    end

    def loaded?
      true
    end

    def ensure_loaded!
      true
    end

    def check_error(_handle)
      true
    end

    def function_available?(name)
      return @error_callback_supported if name.to_sym == :rtmidi_set_error_callback

      true
    end

    def rtmidi_get_version
      "6.0.0"
    end

    def rtmidi_get_compiled_api(pointer, size)
      apis = [Rtmidi::Api::VALUES[:macosx_core], Rtmidi::Api::VALUES[:linux_alsa]]
      return apis.length if pointer.nil? || size.to_i.zero?

      apis.first(size.to_i).each_with_index { |value, index| pointer.put_int32(index * FFI.type_size(:int), value) }
      [size.to_i, apis.length].min
    end

    def rtmidi_api_name(api)
      case api.to_sym
      when :macosx_core then "core"
      when :linux_alsa then "alsa"
      else "unspecified"
      end
    end

    def rtmidi_api_display_name(api)
      case api.to_sym
      when :macosx_core then "CoreMIDI"
      when :linux_alsa then "ALSA"
      else "Unspecified"
      end
    end

    def rtmidi_compiled_api_by_name(name)
      return :macosx_core if name == "core"

      :unspecified
    end

    def rtmidi_open_port(_handle, _number, _name)
      true
    end

    def rtmidi_open_virtual_port(_handle, _name)
      true
    end

    def rtmidi_close_port(_handle)
      true
    end

    def rtmidi_get_port_count(_handle)
      @ports.length
    end

    def rtmidi_get_port_name(_handle, number, buffer, len_ptr)
      name = @ports.fetch(number)
      required = name.bytesize + 1

      if buffer.nil? || buffer.null?
        len_ptr.write_int(required)
        return 0
      end

      len_ptr.write_int(required)
      buffer.write_string(name)
      0
    end

    def rtmidi_set_error_callback(_handle, callback, _user_data)
      @error_callback = callback
      true
    end

    def rtmidi_in_create_default
      @in_handle
    end

    def rtmidi_in_create(_api, _client_name, _queue_size_limit)
      @in_handle
    end

    def rtmidi_in_free(_handle)
      true
    end

    def rtmidi_in_get_current_api(_handle)
      @current_api
    end

    def rtmidi_in_set_callback(_handle, callback, _user_data)
      @message_callback = callback
      true
    end

    def rtmidi_in_cancel_callback(_handle)
      @message_callback = nil
      true
    end

    def rtmidi_in_ignore_types(_handle, sysex, timing, active_sensing)
      @ignore_types_args = [sysex, timing, active_sensing]
      true
    end

    def rtmidi_in_get_message(_handle, message_ptr, size_ptr)
      bytes = @polled_message
      message_ptr.write_array_of_uint8(bytes)
      write_size_t(size_ptr, bytes.length)
      @polled_timestamp
    end

    def rtmidi_out_create_default
      @out_handle
    end

    def rtmidi_out_create(_api, _client_name)
      @out_handle
    end

    def rtmidi_out_free(_handle)
      true
    end

    def rtmidi_out_get_current_api(_handle)
      @current_api
    end

    def rtmidi_out_send_message(_handle, message_ptr, length)
      @sent_messages << message_ptr.read_array_of_uint8(length)
      0
    end

    def trigger_incoming_message(message, timestamp)
      return if @message_callback.nil?

      pointer = FFI::MemoryPointer.new(:uint8, message.length)
      pointer.write_array_of_uint8(message)
      @message_callback.call(timestamp, pointer, message.length, nil)
    end

    def trigger_error(type, message)
      return if @error_callback.nil?

      @error_callback.call(type, message, nil)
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
  end
end
