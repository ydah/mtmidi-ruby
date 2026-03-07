# frozen_string_literal: true

require "rtmidi"

out = Rtmidi::MidiOut.new

if out.port_count.zero?
  warn "No output ports available."
else
  begin
    out.open_port(0)
    out.note_on(0, 60, 100)
    sleep 0.5
    out.note_off(0, 60)
  ensure
    out.close
  end
end
