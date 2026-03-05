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

  it "builds note on/off helper messages" do
    out = described_class.new
    out.open_port(0)

    out.note_on(0, 60, 100)
    out.note_off(0, 60, velocity: 64)

    expect(native.sent_messages).to include([0x90, 60, 100], [0x80, 60, 64])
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
end
