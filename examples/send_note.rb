# frozen_string_literal: true

require "rtmidi"

out = Rtmidi::MidiOut.new
out.open_port(0)
out.note_on(0, 60, 100)
sleep 0.5
out.note_off(0, 60)
out.close
