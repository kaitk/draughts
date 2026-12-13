# 164: Draughts on the Mac App Store

Status: in-progress (1.0.0 build 1 uploaded from 0862b1d8, 2026-12-13; the on-screen checks and
the submission are left)

A macOS platform on the App Store record the iPhone and iPad app has, so one page and one
link serve all three (a universal purchase). Apple's rules, read 2026-12-13, are in
`store/app-store.md`, "The Mac"; the build in `docs/development.md`, "The Mac App Store
build"; why it goes through CMake in `docs/decisions/layout.md`.

## Tried in the sandbox (2026-12-13, M1 Pro, macOS 27.2.1, Xcode 27.2)

The `--store --local` app, and `--dev` where a flag is named. Entitlement: the sandbox alone.

| What | Result |
| --- | --- |
| First launch | opens on ngfx (Metal 4); saves go to the container's `Library/Application Support/kaitk/draughts/` |
| Denials in the system log | one, `mach-lookup com.apple.cmio.registerassistantservice.system-extensions`, once at each of 14 launches: CoreMediaIO's, which the app doesn't call, as the audio starts; nothing fails by it |
| Permissions | no prompt: CoreAudio asks for the microphone's state without prompting as the output opens |
| Saves after a relaunch | the game and the player's file kept |
| Launch arguments, `GOOSE_GFX_HEADLESS`, `DRAUGHTS_DATA`, `DRAUGHTS_RENDERER_TEST` | change nothing in the store build |
| gfx | drawn with `--renderer gfx` (home, the 3D board, About); the store build falls back to it from the crash marker |
| The 3D board | drawn on both renderers |
| Sound | CoreAudio lists the app's output running, its input not; not listened to |
| Full screen | opens filled with `--size full`; the switch itself not tried |
| Quit | a normal quit request ends it; no crash report |
| At rest | 0.2 to 0.9 % CPU |
| The executable | arm64; no flag's name; no `fork`, `posix_spawn`, or `dlopen`; public frameworks only; Metal 4 imported weakly |
| The installed app's saves | the same files, hashes, and times before and after |

Not tried, as they need someone at the screen: sound by ear, resizing, switching full screen,
sleep and wake, the keyboard and mouse, a gamepad, the menu bar, the Dock icon. Not tried at
all: macOS 13 to 26, and the app installed from TestFlight.

The refactor left the others as they were: the iOS release build has the Info.plist, privacy
manifest, imports, and entitlements of 1.0.0 (9); the disk image's app the Info.plist and
imports of 1.0.0. The disk image itself wasn't laid out again, as a volume named Draughts was
mounted.

## What is left

- The user: the on-screen checks; Add Platform, its forms, and the
  submission.
- The TestFlight install of build 1 (a first upload was refused, 90255: the profile in the
  app was readable by its owner alone).
- Progress from the GitHub version: whether to import it.
- The tag `mac-1.0.0` on 0862b1d8 pushed, which the review notes name.

## Acceptance criteria

- [x] `scripts/mac.py --store --local` builds the sandboxed app without the store's
      certificate or profile
- [x] `scripts/mac.py --release` and `scripts/ios.py --release` build what they did
- [ ] The on-screen checks done
- [ ] A signed `.pkg` accepted by App Store Connect and tried through TestFlight
- [x] The listing in `store/`, and the screenshots
- [ ] Approved and released
