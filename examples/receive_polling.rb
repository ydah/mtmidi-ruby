# frozen_string_literal: true

require "rtmidi"

midi_in = Rtmidi::MidiIn.new

if midi_in.port_count.zero?
  warn "No input ports available."
  midi_in.close
  exit 0
end

begin
  midi_in.open_port(0)

  loop do
    packet = midi_in.get_message
    if packet
      message, timestamp = packet
      puts "#{timestamp}: #{message.inspect}"
    end

    sleep 0.001
  end
ensure
  midi_in&.close
end
