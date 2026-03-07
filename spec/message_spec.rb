# frozen_string_literal: true

RSpec.describe Rtmidi::Message do
  describe ".parse" do
    it "parses channel voice messages" do
      expect(described_class.parse([0x92, 64, 96])).to eq(
        described_class::NoteOn.new(channel: 2, note: 64, velocity: 96)
      )

      expect(described_class.parse([0xE1, 0x20, 0x10])).to eq(
        described_class::PitchBend.new(channel: 1, value: 0x20 | (0x10 << 7))
      )
    end

    it "parses system common and realtime messages" do
      expect(described_class.parse([0xF0, 0x7D, 0x01, 0xF7])).to eq(
        described_class::SysEx.new(data: [0x7D, 0x01])
      )
      expect(described_class.parse([0xF2, 0x01, 0x02])).to eq(
        described_class::SongPositionPointer.new(position: 0x01 | (0x02 << 7))
      )
      expect(described_class.parse([0xF8])).to eq(described_class::TimingClock.new)
    end

    it "returns Unknown for unsupported status bytes" do
      expect(described_class.parse([0xF4])).to eq(
        described_class::Unknown.new(bytes: [0xF4])
      )
    end
  end

  describe ".serialize" do
    it "serializes typed channel voice messages" do
      message = described_class::ControlChange.new(channel: 4, controller: 74, value: 99)

      expect(described_class.serialize(message)).to eq([0xB4, 74, 99])
    end

    it "serializes typed system messages" do
      expect(described_class.serialize(described_class::SysEx.new(data: [0x7D, 0x01]))).to eq([0xF0, 0x7D, 0x01, 0xF7])
      expect(described_class.serialize(described_class::SongSelect.new(song: 12))).to eq([0xF3, 12])
      expect(described_class.serialize(described_class::Start.new)).to eq([0xFA])
    end

    it "passes arrays through after validation" do
      expect(described_class.serialize([0x90, 60, 127])).to eq([0x90, 60, 127])
    end

    it "raises for invalid message shapes" do
      expect { described_class.parse([0x90, 60]) }.to raise_error(ArgumentError, /note on message/)
      expect { described_class.serialize(described_class::SongSelect.new(song: 200)) }.to raise_error(ArgumentError, /song must be within 0\.\.127/)
    end
  end
end
