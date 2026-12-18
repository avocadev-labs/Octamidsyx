# Octamidisyx

Small Mac app that sends an Octatrack firmware `.syx` over MIDI, for the Octatrack's startup menu (MIDI UPGRADE).

## Use

1. Connect a MIDI interface's OUT to the Octatrack's 5-pin MIDI IN. The startup menu does not listen to USB.
2. On the Octatrack: power on holding **FUNC**, then choose **MIDI UPGRADE**.
3. In Octamidisyx: choose the file and the MIDI output, tick that the Octatrack is waiting, press **Send**.
4. Watch the Octatrack's screen. MIDI only goes one way here, so the Mac cannot see whether the file was accepted.

It only sends complete, undamaged Octatrack firmware files: every message's maker, device, position and checksum is
checked first. It recognises the official 1.40C file by its SHA-256. A passed check says the file is intact, not that
the firmware in it works.

## Build

See the commands in `CLAUDE.md`. Needs macOS 14 and the Command Line Tools.
