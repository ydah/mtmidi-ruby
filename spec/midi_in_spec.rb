# frozen_string_literal: true

require_relative "support/native_stub"

RSpec.describe Rtmidi::MidiIn do
  let(:native) { SpecSupport::NativeStub.new(polled_message: [0x90, 64, 120], polled_timestamp: 0.5) }

  before do
    stub_const("Rtmidi::Native", native)
  end

  it "polls incoming message data" do
    input = described_class.new
    input.open_port(0)

    expect(input.get_message).to eq([[0x90, 64, 120], 0.5])
  ensure
    input&.close
  end

  it "polls parsed incoming messages when requested" do
    input = described_class.new
    input.open_port(0)

    expect(input.get_message(parsed: true)).to eq([
      Rtmidi::Message::NoteOn.new(channel: 0, note: 64, velocity: 120),
      0.5
    ])
  ensure
    input&.close
  end

  it "invokes callback with incoming message" do
    input = described_class.new
    input.open_port(0)

    received = []
    input.on_message { |message, timestamp| received << [message, timestamp] }

    native.trigger_incoming_message([0x80, 64, 0], 1.25)

    expect(received).to eq([[[0x80, 64, 0], 1.25]])
  ensure
    input&.close
  end

  it "invokes callback with parsed messages when requested" do
    input = described_class.new
    input.open_port(0)

    received = []
    input.on_message(parsed: true) { |message, timestamp| received << [message, timestamp] }

    native.trigger_incoming_message([0xF2, 0x01, 0x02], 1.25)

    expect(received).to eq([[
      Rtmidi::Message::SongPositionPointer.new(position: 0x01 | (0x02 << 7)),
      1.25
    ]])
  ensure
    input&.close
  end

  it "prevents polling while callback is active" do
    input = described_class.new
    input.open_port(0)
    input.on_message { |_message, _timestamp| nil }

    expect { input.get_message }.to raise_error(Rtmidi::InvalidUseError, /callback is set/)
  ensure
    input&.close
  end

  it "prevents duplicate callback registration" do
    input = described_class.new
    input.open_port(0)
    input.on_message { |_message, _timestamp| nil }

    expect { input.on_message { |_message, _timestamp| nil } }.to raise_error(Rtmidi::InvalidUseError, /already set/)
  ensure
    input&.close
  end

  it "forwards ignore_types settings" do
    input = described_class.new
    input.ignore_types(sysex: false, timing: true, active_sensing: false)

    expect(native.ignore_types_args).to eq([false, true, false])
  ensure
    input&.close
  end

  it "works when native error callbacks are unavailable" do
    native_without_error_callback = SpecSupport::NativeStub.new(
      polled_message: [0x90, 64, 120],
      polled_timestamp: 0.5,
      error_callback_supported: false
    )
    stub_const("Rtmidi::Native", native_without_error_callback)

    input = described_class.new
    input.open_port(0)

    expect(input.get_message).to eq([[0x90, 64, 120], 0.5])
  ensure
    input&.close
  end
end
