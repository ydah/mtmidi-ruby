# frozen_string_literal: true

module Rtmidi
  module Message
    NoteOff = Struct.new(:channel, :note, :velocity, keyword_init: true)
    NoteOn = Struct.new(:channel, :note, :velocity, keyword_init: true)
    PolyAftertouch = Struct.new(:channel, :note, :pressure, keyword_init: true)
    ControlChange = Struct.new(:channel, :controller, :value, keyword_init: true)
    ProgramChange = Struct.new(:channel, :program, keyword_init: true)
    ChannelAftertouch = Struct.new(:channel, :pressure, keyword_init: true)
    PitchBend = Struct.new(:channel, :value, keyword_init: true)
    SysEx = Struct.new(:data, keyword_init: true)
    TimeCodeQuarterFrame = Struct.new(:message_type, :value, keyword_init: true)
    SongPositionPointer = Struct.new(:position, keyword_init: true)
    SongSelect = Struct.new(:song, keyword_init: true)
    TuneRequest = Struct.new(nil, keyword_init: true)
    TimingClock = Struct.new(nil, keyword_init: true)
    Start = Struct.new(nil, keyword_init: true)
    Continue = Struct.new(nil, keyword_init: true)
    Stop = Struct.new(nil, keyword_init: true)
    ActiveSensing = Struct.new(nil, keyword_init: true)
    SystemReset = Struct.new(nil, keyword_init: true)
    Unknown = Struct.new(:bytes, keyword_init: true)

    class << self
      def parse(message)
        bytes = normalize_bytes(message, allow_empty: false)
        status = bytes[0]

        return parse_system_message(status, bytes) if status >= 0xF0

        parse_channel_message(status, bytes)
      end

      def serialize(message)
        case message
        when Array
          normalize_bytes(message, allow_empty: false)
        when NoteOff
          [status_byte(0x80, message.channel), data_byte(message.note, "note"), data_byte(message.velocity, "velocity")]
        when NoteOn
          [status_byte(0x90, message.channel), data_byte(message.note, "note"), data_byte(message.velocity, "velocity")]
        when PolyAftertouch
          [status_byte(0xA0, message.channel), data_byte(message.note, "note"), data_byte(message.pressure, "pressure")]
        when ControlChange
          [status_byte(0xB0, message.channel), data_byte(message.controller, "controller"), data_byte(message.value, "value")]
        when ProgramChange
          [status_byte(0xC0, message.channel), data_byte(message.program, "program")]
        when ChannelAftertouch
          [status_byte(0xD0, message.channel), data_byte(message.pressure, "pressure")]
        when PitchBend
          bend = integer_in_range(message.value, 0, 16_383, "value")
          [status_byte(0xE0, message.channel), bend & 0x7F, (bend >> 7) & 0x7F]
        when SysEx
          serialize_sysex(message.data)
        when TimeCodeQuarterFrame
          message_type = integer_in_range(message.message_type, 0, 7, "message_type")
          value = integer_in_range(message.value, 0, 15, "value")
          [0xF1, (message_type << 4) | value]
        when SongPositionPointer
          position = integer_in_range(message.position, 0, 16_383, "position")
          [0xF2, position & 0x7F, (position >> 7) & 0x7F]
        when SongSelect
          [0xF3, data_byte(message.song, "song")]
        when TuneRequest
          [0xF6]
        when TimingClock
          [0xF8]
        when Start
          [0xFA]
        when Continue
          [0xFB]
        when Stop
          [0xFC]
        when ActiveSensing
          [0xFE]
        when SystemReset
          [0xFF]
        when Unknown
          normalize_bytes(message.bytes, allow_empty: false)
        else
          raise ArgumentError, "unsupported MIDI message: #{message.inspect}"
        end
      end

      private

      def parse_channel_message(status, bytes)
        channel = status & 0x0F

        case status & 0xF0
        when 0x80
          expect_length!(bytes, 3, "note off")
          NoteOff.new(channel: channel, note: bytes[1], velocity: bytes[2])
        when 0x90
          expect_length!(bytes, 3, "note on")
          NoteOn.new(channel: channel, note: bytes[1], velocity: bytes[2])
        when 0xA0
          expect_length!(bytes, 3, "poly aftertouch")
          PolyAftertouch.new(channel: channel, note: bytes[1], pressure: bytes[2])
        when 0xB0
          expect_length!(bytes, 3, "control change")
          ControlChange.new(channel: channel, controller: bytes[1], value: bytes[2])
        when 0xC0
          expect_length!(bytes, 2, "program change")
          ProgramChange.new(channel: channel, program: bytes[1])
        when 0xD0
          expect_length!(bytes, 2, "channel aftertouch")
          ChannelAftertouch.new(channel: channel, pressure: bytes[1])
        when 0xE0
          expect_length!(bytes, 3, "pitch bend")
          PitchBend.new(channel: channel, value: bytes[1] | (bytes[2] << 7))
        else
          Unknown.new(bytes: bytes)
        end
      end

      def parse_system_message(status, bytes)
        case status
        when 0xF0
          SysEx.new(data: bytes[1..-2] || [])
        when 0xF1
          expect_length!(bytes, 2, "time code quarter frame")
          TimeCodeQuarterFrame.new(message_type: (bytes[1] >> 4) & 0x07, value: bytes[1] & 0x0F)
        when 0xF2
          expect_length!(bytes, 3, "song position pointer")
          SongPositionPointer.new(position: bytes[1] | (bytes[2] << 7))
        when 0xF3
          expect_length!(bytes, 2, "song select")
          SongSelect.new(song: bytes[1])
        when 0xF6
          TuneRequest.new
        when 0xF8
          TimingClock.new
        when 0xFA
          Start.new
        when 0xFB
          Continue.new
        when 0xFC
          Stop.new
        when 0xFE
          ActiveSensing.new
        when 0xFF
          SystemReset.new
        else
          Unknown.new(bytes: bytes)
        end
      end

      def serialize_sysex(data)
        bytes = normalize_bytes(data, allow_empty: true)
        return [0xF0, 0xF7] if bytes.empty?

        return bytes if bytes[0] == 0xF0 && bytes[-1] == 0xF7
        raise ArgumentError, "sysex data with 0xF0 prefix must end with 0xF7" if bytes[0] == 0xF0

        [0xF0, *bytes, 0xF7]
      end

      def status_byte(base, channel)
        base | integer_in_range(channel, 0, 15, "channel")
      end

      def data_byte(value, label)
        integer_in_range(value, 0, 127, label)
      end

      def integer_in_range(value, min, max, label)
        integer = begin
          Integer(value)
        rescue ArgumentError, TypeError
          raise ArgumentError, "#{label} must be an Integer"
        end

        return integer if integer >= min && integer <= max

        raise ArgumentError, "#{label} must be within #{min}..#{max}"
      end

      def normalize_bytes(message, allow_empty:)
        raise ArgumentError, "message must be an Array" unless message.is_a?(Array)
        raise ArgumentError, "message must not be empty" if !allow_empty && message.empty?

        message.each_with_index.map do |byte, index|
          integer_in_range(byte, 0, 255, "message[#{index}]")
        end
      end

      def expect_length!(bytes, minimum, label)
        return if bytes.length >= minimum

        raise ArgumentError, "#{label} message must contain at least #{minimum} bytes"
      end
    end
  end
end
