# frozen_string_literal: true

module Rtmidi
  class MidiIn
    DEFAULT_CLIENT_NAME = "Rtmidi Ruby Client"
    DEFAULT_PORT_NAME = "Rtmidi Input"
    DEFAULT_QUEUE_SIZE_LIMIT = 1024
    POLL_BUFFER_SIZE = 65_536

    class Release
      def initialize(handle)
        @handle = handle
        @mutex = Mutex.new
      end

      def call(*)
        free
      end

      def free
        @mutex.synchronize do
          return if @handle.nil? || @handle.null?

          Native.rtmidi_in_free(@handle)
          @handle = nil
        end
      end
    end

    def initialize(api: :unspecified, client_name: DEFAULT_CLIENT_NAME, queue_size_limit: DEFAULT_QUEUE_SIZE_LIMIT)
      Native.ensure_loaded!
      queue_limit = integer_for(queue_size_limit, "queue_size_limit")

      @mutex = Mutex.new
      @port_open = false
      @closed = false
      @last_async_error = nil
      @user_error_callback = nil
      @error_callback = nil
      @message_callback = nil

      @handle = Native.rtmidi_in_create(Api.normalize(api), client_name.to_s, queue_limit)
      raise Error, "failed to create RtMidi input device" if @handle.nil? || @handle.null?

      @release = Release.new(@handle)
      ObjectSpace.define_finalizer(self, @release)

      setup_error_callback
      Native.check_error(@handle)
    end

    def port_count
      with_device_lock do
        port_count_locked
      end
    end

    def port_name(number)
      with_device_lock do
        port_name_locked(normalize_port_number(number, port_count_locked))
      end
    end

    def port_names
      with_device_lock do
        count = port_count_locked
        Array.new(count) { |index| port_name_locked(index) }
      end
    end

    def open_port(number, name: DEFAULT_PORT_NAME)
      with_device_lock do
        index = normalize_port_number(number, port_count_locked)
        Native.rtmidi_open_port(@handle, index, name.to_s)
        Native.check_error(@handle)
        @port_open = true
      end
      self
    end

    def open_virtual_port(name: "Rtmidi Virtual Input")
      with_device_lock do
        Native.rtmidi_open_virtual_port(@handle, name.to_s)
        Native.check_error(@handle)
        @port_open = true
      end
      self
    end

    def close_port
      with_device_lock do
        Native.rtmidi_close_port(@handle)
        Native.check_error(@handle)
        @port_open = false
      end
      self
    end

    def port_open?
      @mutex.synchronize { @port_open }
    end

    def current_api
      with_device_lock do
        Api.normalize(Native.rtmidi_in_get_current_api(@handle))
      end
    end

    def current_api_name
      Rtmidi.api_name(current_api)
    end

    def current_api_display_name
      Rtmidi.api_display_name(current_api)
    end

    def set_callback(parsed: false, &block)
      raise ArgumentError, "block required" unless block

      with_device_lock do
        raise InvalidUseError, "callback already set" if @message_callback

        @message_callback = proc do |timestamp, msg_ptr, msg_size, _user_data|
          bytes = if msg_ptr.nil? || msg_ptr.null? || msg_size.to_i <= 0
                    []
                  else
                    msg_ptr.read_array_of_uint8(msg_size.to_i)
                  end
          payload = parsed ? Rtmidi::Message.parse(bytes) : bytes
          block.call(payload, timestamp)
        rescue StandardError => e
          @mutex.synchronize { @last_async_error ||= e }
        end

        Native.rtmidi_in_set_callback(@handle, @message_callback, nil)
        Native.check_error(@handle)
      end
      self
    end
    alias on_message set_callback

    def cancel_callback
      with_device_lock do
        if @message_callback
          Native.rtmidi_in_cancel_callback(@handle)
          Native.check_error(@handle)
          @message_callback = nil
        end
      end
      self
    end

    def get_message(parsed: false)
      with_device_lock do
        raise InvalidUseError, "get_message cannot be used while callback is set" if @message_callback

        buffer = FFI::MemoryPointer.new(:uint8, POLL_BUFFER_SIZE)
        size_ptr = FFI::MemoryPointer.new(:size_t, 1)
        Native.write_size_t(size_ptr, POLL_BUFFER_SIZE)

        timestamp = Native.rtmidi_in_get_message(@handle, buffer, size_ptr)
        Native.check_error(@handle)

        size = Native.read_size_t(size_ptr)
        return nil if size.zero?

        bytes = buffer.read_array_of_uint8(size)
        [parsed ? Rtmidi::Message.parse(bytes) : bytes, timestamp]
      end
    end

    def ignore_types(sysex: true, timing: true, active_sensing: true)
      with_device_lock do
        Native.rtmidi_in_ignore_types(@handle, !!sysex, !!timing, !!active_sensing)
        Native.check_error(@handle)
      end
      self
    end

    def on_error(&block)
      raise ArgumentError, "block required" unless block

      @mutex.synchronize { @user_error_callback = block }
      self
    end

    def close
      @mutex.synchronize do
        return if @closed

        begin
          if @message_callback
            Native.rtmidi_in_cancel_callback(@handle)
            Native.check_error(@handle)
            @message_callback = nil
          end

          if @port_open
            Native.rtmidi_close_port(@handle)
            Native.check_error(@handle)
            @port_open = false
          end
        ensure
          @release&.free
          @handle = nil
          @closed = true
        end
      end
      nil
    end

    def closed?
      @mutex.synchronize { @closed }
    end

    private

    def setup_error_callback
      return unless Native.function_available?(:rtmidi_set_error_callback)

      @error_callback = proc do |type, error_text, _user_data|
        callback = @mutex.synchronize { @user_error_callback }

        if callback
          callback.call(type, error_text)
        elsif Rtmidi.warning_type?(type)
          warn "[Rtmidi #{type}] #{error_text}"
        else
          @mutex.synchronize { @last_async_error ||= Rtmidi.error_for(type, error_text) }
        end
      rescue StandardError => e
        @mutex.synchronize { @last_async_error ||= e }
      end

      Native.rtmidi_set_error_callback(@handle, @error_callback, nil)
      Native.check_error(@handle)
    end

    def with_device_lock
      @mutex.synchronize do
        raise InvalidUseError, "device is closed" if @closed

        raise_pending_async_error!
        yield
      end
    end

    def raise_pending_async_error!
      error = @last_async_error
      @last_async_error = nil
      raise error unless error.nil?
    end

    def port_count_locked
      count = Native.rtmidi_get_port_count(@handle)
      Native.check_error(@handle)
      count
    end

    def port_name_locked(number)
      len_ptr = FFI::MemoryPointer.new(:int, 1)
      len_ptr.write_int(0)
      Native.rtmidi_get_port_name(@handle, number, nil, len_ptr)
      Native.check_error(@handle)

      length = len_ptr.read_int
      return "" if length <= 0

      buffer = FFI::MemoryPointer.new(:char, length)
      len_ptr.write_int(length)
      Native.rtmidi_get_port_name(@handle, number, buffer, len_ptr)
      Native.check_error(@handle)
      buffer.read_string
    end

    def normalize_port_number(number, count)
      port = integer_for(number, "port")
      raise NoDevicesError, "no MIDI ports available" if count.zero?

      return port if port >= 0 && port < count

      raise InvalidPortError, "invalid port index #{port} (available: 0...#{count})"
    end

    def integer_for(value, label)
      Integer(value)
    rescue ArgumentError, TypeError
      raise ArgumentError, "#{label} must be an Integer"
    end
  end
end
