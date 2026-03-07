# frozen_string_literal: true

require "rtmidi"

midi_in = Rtmidi::MidiIn.new
midi_out = Rtmidi::MidiOut.new

begin
  midi_in.open_virtual_port(name: "Rtmidi Ruby Virtual In")
  midi_out.open_virtual_port(name: "Rtmidi Ruby Virtual Out")

  puts "Virtual ports opened."
  puts "Connect them from your MIDI patchbay / DAW, then send/receive as needed."

  sleep
ensure
  midi_out&.close
  midi_in&.close
end
