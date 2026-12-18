# Octamidisyx

Mac app (Swift, no Xcode project) that sends an Octatrack firmware `.syx` over MIDI DIN.

| Task | Command |
|---|---|
| Gate (lint, tests, build) | `./scripts/check.sh` |
| Tests only | `./build.sh --test` |
| Install on this Mac | `./build.sh --install` |
| Land a branch | `./scripts/land.sh <branch>` |

- `Sources/Core`: file check, pacing, CoreMIDI. No UI imports; the tests compile it directly.
- `Sources/App`: `UploadStore` holds all state; views only show it.
- Tests with real files: set `STOCK_SYX`, `OTHER_OCTATRACK_SYX`, `RYTM_SYX`. `REAL_PACE=3000` sends at DIN speed.
- Never commit Elektron files (`*.syx`, `*.bin` are ignored). Never send to a real Octatrack from a test or an agent.
- `--install` refuses while the app is open: it could be in the middle of an upload.
