# frozen_string_literal: true

RSpec.describe Rtmidi::Native do
  it "defines API enum values" do
    expect(Rtmidi::Api::VALUES).to include(
      unspecified: 0,
      macosx_core: 1,
      linux_alsa: 2,
      unix_jack: 3,
      windows_mm: 4,
      rtmidi_dummy: 5,
      web_midi_api: 6,
      windows_uwp: 7,
      android_amidi: 8,
      num_apis: 9
    )
  end

  it "responds to all C API bindings" do
    functions = %i[
      rtmidi_get_version
      rtmidi_get_compiled_api
      rtmidi_api_name
      rtmidi_api_display_name
      rtmidi_compiled_api_by_name
      rtmidi_open_port
      rtmidi_open_virtual_port
      rtmidi_close_port
      rtmidi_get_port_count
      rtmidi_get_port_name
      rtmidi_set_error_callback
      rtmidi_in_create_default
      rtmidi_in_create
      rtmidi_in_free
      rtmidi_in_get_current_api
      rtmidi_in_set_callback
      rtmidi_in_cancel_callback
      rtmidi_in_ignore_types
      rtmidi_in_get_message
      rtmidi_out_create_default
      rtmidi_out_create
      rtmidi_out_free
      rtmidi_out_get_current_api
      rtmidi_out_send_message
    ]

    functions.each do |function|
      expect(described_class).to respond_to(function)
    end
  end

  it "raises informative LoadError when librtmidi is missing" do
    skip "librtmidi is installed on this system" if described_class.loaded?

    expect { described_class.ensure_loaded! }.to raise_error(LoadError, /librtmidi が見つかりません/)
  end

  it "returns RtMidi version when librtmidi is available" do
    skip "librtmidi is not installed on this system" unless described_class.loaded?

    expect(described_class.rtmidi_get_version).to be_a(String)
    expect(described_class.rtmidi_get_version).not_to be_empty
  end
end
