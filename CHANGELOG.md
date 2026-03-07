# Changelog

All notable changes to this project will be documented in this file.

## [Unreleased]

- Added typed MIDI parse/serialize support under `Rtmidi::Message`.
- Added `parsed: true` support to `MidiIn#get_message` and `MidiIn#on_message`.
- Added high-level system/common output helpers such as `sysex`, `song_select`, `start`, and `system_reset`.
- Added `MidiOut#nrpn` helper for sending NRPN control sequences.

## [0.1.0] - 2026-03-06

- Initial release of `rtmidi-ruby`.
- Added full FFI bindings for RtMidi C API (`rtmidi_c.h`) under `Rtmidi::Native`.
- Added high-level `Rtmidi::MidiIn` and `Rtmidi::MidiOut` classes.
- Added callback and polling input support.
- Added convenience MIDI send helpers (`note_on`, `control_change`, etc.).
- Added API utility methods (`Rtmidi.version`, `Rtmidi.compiled_apis`, etc.).
- Added RSpec unit tests and runnable examples.
