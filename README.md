# rtmidi-ruby

`rtmidi-ruby` is a Ruby FFI binding for the RtMidi C API (`rtmidi_c.h`).
It provides:

- full low-level bindings via `Rtmidi::Native`
- high-level, Ruby-idiomatic `Rtmidi::MidiIn` / `Rtmidi::MidiOut`
- callback and polling based MIDI input
- cross-platform support (macOS, Linux, Windows) through system `librtmidi`

## Installation

Add this line to your application's Gemfile:

```ruby
gem "rtmidi-ruby"
```

And then execute:

```bash
bundle install
```

Or install it yourself as:

```bash
gem install rtmidi-ruby
```

## System library requirement

This gem loads an installed `librtmidi`.

- macOS: `brew install rtmidi`
- Ubuntu/Debian: `sudo apt install librtmidi-dev`
- Fedora: `sudo dnf install rtmidi-devel`
- Arch: `sudo pacman -S rtmidi`
- Windows: install RtMidi DLL and place it on `PATH`

You can also set `RTMIDI_LIB_PATH` to an explicit library path.

## Usage

### List ports

```ruby
require "rtmidi"

puts "RtMidi version: #{Rtmidi.version}"
puts "Compiled APIs: #{Rtmidi.compiled_apis.inspect}"

out = Rtmidi::MidiOut.new
puts "Output ports:"
out.port_names.each_with_index { |name, i| puts "  #{i}: #{name}" }
out.close

input = Rtmidi::MidiIn.new
puts "Input ports:"
input.port_names.each_with_index { |name, i| puts "  #{i}: #{name}" }
input.close
```

### Send Note On/Off

```ruby
require "rtmidi"

out = Rtmidi::MidiOut.new
out.open_port(0)
out.note_on(0, 60, 100)
sleep 0.5
out.note_off(0, 60)
out.close
```

### Receive with callback

```ruby
require "rtmidi"

midi_in = Rtmidi::MidiIn.new
midi_in.ignore_types(sysex: false, timing: false, active_sensing: false)
midi_in.open_port(0)

midi_in.on_message do |message, timestamp|
  puts "#{timestamp}: #{message.inspect}"
end

sleep
ensure
  midi_in&.close
```

### Receive typed messages

```ruby
require "rtmidi"

midi_in = Rtmidi::MidiIn.new
midi_in.open_port(0)

midi_in.on_message(parsed: true) do |message, timestamp|
  p [message.class, message, timestamp]
end
```

### Receive with polling

```ruby
require "rtmidi"

midi_in = Rtmidi::MidiIn.new
midi_in.open_port(0)

loop do
  packet = midi_in.get_message
  next if packet.nil?

  message, timestamp = packet
  puts "#{timestamp}: #{message.inspect}"
end
ensure
  midi_in&.close
```

### Send system/common messages

```ruby
require "rtmidi"

out = Rtmidi::MidiOut.new
out.open_port(0)
out.sysex([0x7D, 0x01])
out.song_select(3)
out.start
out.nrpn(0, 0x1234, 0x0567)
```

### Low-level API

```ruby
require "rtmidi"

handle = Rtmidi::Native.rtmidi_out_create_default
count = Rtmidi::Native.rtmidi_get_port_count(handle)
puts "#{count} output ports found"
Rtmidi::Native.rtmidi_out_free(handle)
```

## Callback notes

- Keep callback processing lightweight.
- For heavy work, forward events to a `Queue` and process in another thread.
- Do not call `close` / `close_port` from inside the input callback.
- `parsed: true` converts raw bytes to `Rtmidi::Message::*` structs before yielding.

## Development

```bash
bundle install
bundle exec rspec
```

## License

Released under the MIT License. See `LICENSE.txt`.
