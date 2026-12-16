# Decisions

- 2026-12-16: Own small app, window as in the approved mock-up (name chosen by the user).
- 2026-12-16: Pace is 3,000 bytes/s (slow: 1,500), just under DIN's 3,125, and lost time is never caught up. The
  Octatrack gives no answer, so the only protection against a full buffer is not to overrun it.
- 2026-12-16: Files that are damaged, incomplete or for another machine cannot be sent, with no override.
- 2026-12-16: Outputs named "Octatrack" are hidden, because the startup menu only listens to the DIN input.
