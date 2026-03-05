# frozen_string_literal: true

require "rtmidi"

midi_in = Rtmidi::MidiIn.new
midi_in.ignore_types(sysex: false, timing: false, active_sensing: false)
midi_in.open_port(0)

midi_in.on_message do |message, timestamp|
  puts "#{timestamp}: #{message.map { |b| format('%02X', b) }.join(' ')}"
end

puts "Listening... (Ctrl-C to quit)"
sleep
ensure
  midi_in&.close
