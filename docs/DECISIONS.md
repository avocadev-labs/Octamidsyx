# Decisions

- 2026-12-16: Own small app, window as in the approved mock-up (name chosen by the user).
- 2026-12-16: Pace is 3,000 bytes/s (slow: 1,500), just under DIN's 3,125, and lost time is never caught up. The
  Octatrack gives no answer, so the only protection against a full buffer is not to overrun it.
- 2026-12-16: Files that are damaged, incomplete or for another machine cannot be sent, with no override.
- 2026-12-16: The Octatrack's own USB port is hidden (its startup menu only listens to the DIN input), and ports made
  by software are labelled, because an upload to one would look finished without reaching the Octatrack.
- 2026-12-16: Sending runs apart from the window, so nothing on screen can pause an upload.
