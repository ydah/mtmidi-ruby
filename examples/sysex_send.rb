# frozen_string_literal: true

require "rtmidi"

# Example SysEx payload (manufacturer-specific example):
# F0 7D 10 01 F7
message = [0xF0, 0x7D, 0x10, 0x01, 0xF7]

out = Rtmidi::MidiOut.new
out.open_port(0)
out.send_message(message)
out.close
