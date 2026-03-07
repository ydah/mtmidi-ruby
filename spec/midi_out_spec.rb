# frozen_string_literal: true

require_relative "support/native_stub"

RSpec.describe Rtmidi::MidiOut do
  let(:native) { SpecSupport::NativeStub.new }

  before do
    stub_const("Rtmidi::Native", native)
  end

  it "opens a port and sends a message" do
    out = described_class.new
    out.open_port(0)
    out.send_message([0x90, 60, 127])

    expect(native.sent_messages.last).to eq([0x90, 60, 127])
  ensure
    out&.close
  end

  it "sends typed messages" do
    out = described_class.new
    out.open_port(0)
    out.send_message(Rtmidi::Message::ProgramChange.new(channel: 1, program: 10))

    expect(native.sent_messages.last).to eq([0xC1, 10])
  ensure
    out&.close
  end

  it "builds note on/off helper messages" do
    out = described_class.new
    out.open_port(0)

    out.note_on(0, 60, 100)
    out.note_off(0, 60, velocity: 64)

    expect(native.sent_messages).to include([0x90, 60, 100], [0x80, 60, 64])
  ensure
    out&.close
  end

  it "builds system common and realtime helper messages" do
    out = described_class.new
    out.open_port(0)

    out.sysex([0x7D, 0x01])
    out.time_code_quarter_frame(2, 15)
    out.song_position_pointer(0x201)
    out.song_select(12)
    out.tune_request
    out.timing_clock
    out.start
    out.continue
    out.stop
    out.active_sensing
    out.system_reset

    expect(native.sent_messages).to eq([
      [0xF0, 0x7D, 0x01, 0xF7],
      [0xF1, 0x2F],
      [0xF2, 0x01, 0x04],
      [0xF3, 12],
      [0xF6],
      [0xF8],
      [0xFA],
      [0xFB],
      [0xFC],
      [0xFE],
      [0xFF]
    ])
  ensure
    out&.close
  end

  it "builds NRPN helper messages" do
    out = described_class.new
    out.open_port(0)

    out.nrpn(2, 0x1234, 0x0567)

    expect(native.sent_messages).to eq([
      [0xB2, 99, 0x24],
      [0xB2, 98, 0x34],
      [0xB2, 6, 0x0A],
      [0xB2, 38, 0x67]
    ])
  ensure
    out&.close
  end

  it "raises when sending without an open port" do
    out = described_class.new

    expect { out.send_message([0x90, 60, 127]) }.to raise_error(Rtmidi::InvalidUseError, /port is not open/)
  ensure
    out&.close
  end

  it "raises for invalid MIDI channel" do
    out = described_class.new
    out.open_port(0)

    expect { out.note_on(16, 60, 100) }.to raise_error(ArgumentError, /channel must be within 0..15/)
  ensure
    out&.close
  end

  it "exposes current API information" do
    out = described_class.new

    expect(out.current_api).to eq(:macosx_core)
    expect(out.current_api_name).to eq("core")
    expect(out.current_api_display_name).to eq("CoreMIDI")
  ensure
    out&.close
  end

  it "works when native error callbacks are unavailable" do
    native_without_error_callback = SpecSupport::NativeStub.new(error_callback_supported: false)
    stub_const("Rtmidi::Native", native_without_error_callback)

    out = described_class.new
    out.open_port(0)
    out.send_message([0x90, 60, 127])

    expect(native_without_error_callback.sent_messages.last).to eq([0x90, 60, 127])
  ensure
    out&.close
  end
end
