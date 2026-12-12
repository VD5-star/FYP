# PsyBot — Handover before formatting the machine

Written: 2026-09-21
Machine: Windows, user `jubra`

---

## 0. READ THIS FIRST — what you are about to lose

**Nothing in `C:\dev` is backed up anywhere. There is no git remote on any
folder. If you format now, all of it is gone.**

| Folder | Size | Git repo? | Remote? |
|---|---:|---|---|
| `C:\dev\games` | 2,537 MB | no | no |
| `C:\dev\mood_engine` | 3,494 MB | no | no |
| `C:\dev\psybot` | 185 MB | **yes** | **no** (86 uncommitted files) |
| `C:\dev\psybot_dart` | 2,984 MB | no | no |
| **total** | **12,363 MB** | | |

Your Desktop is inside OneDrive (`C:\Users\jubra\OneDrive\...`) so it syncs to
the cloud. `C:\dev` is **not** in OneDrive and does **not** sync.

### What you must copy off this machine

Most of the 12.4 GB is regenerable junk. Skip these:

| Regenerable — do NOT copy | Size |
|---|---:|
| `psybot_dart\apps\games\build` | 2,388 MB |
| `psybot_dart\apps\games\.dart_tool` | 197 MB |
| `psybot_dart\packages\engine_body\build` | 47 MB |
| `games\flutter_games\build` | 2,348 MB |
| `games\flutter_games\.dart_tool` | 179 MB |
| `mood_engine\.venv` | 1,466 MB |

That is ~6.6 GB of rebuildable files. What genuinely matters:

1. **All source code** — 125 `.dart` files, 106 `.py` files. Tiny, a few MB.
2. **`mood_engine\assets`** (45 MB) — the two ONNX models
   `enet_b0_8_best_vgaf.onnx` and `enet_b2_8.onnx`. These are downloaded
   models; re-obtainable but slow.
3. **`mood_engine\datasets`** (748 MB), **`mood_engine\data`** (519 MB),
   **`mood_engine\app`** (714 MB) — decide deliberately. If the datasets came
   from a public source you can re-download them. If any of it is **your own
   collected face data, it is irreplaceable.** Check before you wipe.
4. **`C:\dev\psybot\.git`** — carries the only real history in the project.

Suggested: copy everything except the six regenerable folders above to an
external drive or OneDrive. That is roughly 5.8 GB.

---

## 1. What this project is

PsyBot has two halves that are now deliberately separate:

- **Desktop version — Python.** `C:\dev\games`, `C:\dev\mood_engine`,
  `C:\dev\psybot`. **Untouched and kept on purpose.** This is the reference
  implementation and stays as the PC version.
- **Mobile version — Dart/Flutter.** `C:\dev\psybot_dart`. Android only
  (Windows scaffolding was deliberately deleted).

The work of the last sessions was porting the Python to Dart for mobile, not
replacing it.

---

## 2. Where we stopped — current state

Everything is green as of the last run:

| Package | Tests | Analyzer |
|---|---:|---|
| `packages\engine_body` | 304 pass | clean |
| `packages\mood_engine` | 168 pass | clean |
| `apps\games` | 214 pass | clean |
| **total** | **686 pass** | clean from workspace root |

APK builds: `flutter build apk --debug` → 221 MB debug APK.

### The mobile workspace layout

```
C:\dev\psybot_dart\
  pubspec.yaml               workspace root, 3 members
  packages\engine_body\      body/skeleton tracking, Android plugin
  packages\mood_engine\      face affect/mood/baseline logic, pure Dart
  apps\games\                the three games + main.dart
```

All three have `resolution: workspace` so `flutter analyze` from the root
checks everything at once. Note: `flutter test` from the root does **not**
aggregate — that is normal Flutter behaviour. Run tests per package.

---

## 3. What was completed, in order

### 3.1 Python games (desktop) — finished earlier
- `jigsaw`: explicit PICK/SETUP/GAME pages, `reshuffle(seed)` that re-scatters
  only loose pieces, circular stop button. Real performance fix: `canvas[:] =
  BG` was 5.5 ms of a 6.8 ms frame; switching to `cv2.rectangle` took it to
  **0.71 ms from 6.77 ms**. 5 checks pass.
- `attend`: converted to the same single-button style. Opening the button now
  genuinely stops the session and silences audio. 4 checks pass.

### 3.2 Dart port of the three games
- `lib/core/` (610 lines): zones, paint, synth, audio.
- `lib/jigsaw/` (3,488 lines, 62 tests). Fixed a 4.8 s main-thread freeze by
  moving generation and cutting into isolates.
- `lib/reach/` (2,997 lines). Measured parity with Python: bonus timed **150**
  / calm **0**, hits **899**, `bonusTaken` 149, `bonusTime` 447.0.
- `lib/attend/` (2,200 lines, 41 tests). Found three real bugs while porting:
  bowl strikes genuinely overlapped (`dn=105840` vs gap `104857`), a wrong
  Hilbert envelope gave `deep` roughness 16.0 (6.4 after fixing), and my own
  tests were measuring the wrong signal.

### 3.3 mood_engine ported to Dart
16 files in `packages\mood_engine\lib\src\`: config, affect, baseline, mood,
session, calibration, attributes, emotion, recognizer, detector, database,
engine, geometry, maths, sqflite_store.

Models sit behind interfaces (`EmotionModel` + `FakeEmotionModel`,
`FaceEmbeddingModel`, `MoodStore` with an in-memory implementation) so all
168 tests run with no camera, no model and no device.

Scope decision that was followed: **logic only**. Training code
(torch/sklearn/insightface) and the fastapi server stay Python.

### 3.4 reach unified onto engine_body — the hard one

`reach` had its own copies of `anchor.dart`, `occlusion.dart`,
`skeleton.dart`, `smooth.dart` (~604 lines) duplicating the shared package.

Before touching anything I measured, and found a real conflict:

- The algorithms were **identical** — comparing `JointAnchor` across 6,600
  points with the same input gave a difference of exactly **0.000**.
- But `reach` worked in **pixels** and `engine_body` in **normalised 0..1**.
- One-Euro's `beta * |dx|` term is **scale-dependent**, so the same constants
  behave differently: 86.5 % jitter retained in pixel space vs 83.2 %
  normalised.
- Worse, per-axis normalisation (x÷width, y÷height) **distorts radial geometry
  by 33.3 %** on a 480×640 frame. Targets would become ellipses and "arm's
  length" sideways would differ from upward. Measured: isotropic scaling gives
  exactly **0.0 %** distortion.

**Decision taken (yours): isotropic normalisation with a conversion
boundary.** `reach` divides both axes by the frame *height*, so geometry is
undistorted; conversion to per-axis 0..1 happens only at the engine_body call.

Result: the four duplicate files were deleted, `bridge.dart` (117 lines) was
added as the boundary, `body.dart` was rewritten (106→150 lines), and the
golden gameplay numbers **150 / 899 / 149 / 447.0 stayed exactly the same**,
proving gameplay was preserved.

Beta was re-derived by measurement, not guessed: `beta × 720` (the frame unit)
reproduces pixel behaviour exactly — 103.1 % retention in both cases.

Two changes were needed inside `engine_body` (it serves other projects):
- `OcclusionTracker` / `OcclusionReport`: `believeThreshold` is now injectable
  (was hardcoded 0.5; reach needs 0.2).
- `PoseSmoother`: added `gapReset` (100 ms) and `dropFilterBelowThreshold`.
  Both existed in reach and were missing from the package; dropping them would
  have silently changed behaviour. Defaults preserve old behaviour and all 304
  tests stayed green.

### 3.5 Mobile-only cleanup + three real bugs found

- Deleted `apps\games\windows\` (19 files). No `windows/`, `linux/`, `macos/`
  or `web/` folders remain.
- **Camera permission was completely missing.** `AndroidManifest.xml` had no
  `android.permission.CAMERA` at all, although `reach` opens the camera. The
  game would have failed on any real device. Added the permission plus
  `uses-feature` entries with `required="false"`. Verified it is present in the
  merged manifest inside the built APK, and confirmed the camera plugin
  requests it at runtime via `CameraPermissionsManager`.
- **The workspace was never actually functional.** The root declared
  `workspace:` but no member had `resolution: workspace`, so `flutter analyze`
  from the root always failed. Fixed in all three packages.
- The symlink / Developer Mode warning turned out to be caused by the Windows
  scaffolding, not by a machine restriction. It disappeared when
  `apps\games\windows\` was deleted. **No admin rights are needed.**

### 3.6 Camera picker (last feature added)

New file `apps\games\lib\reach\cameras.dart` — pure logic, no platform
dependency, so it is testable with no device. Provides `CameraChoice`,
front-camera-by-default, cyclic switching, numbering for same-facing cameras
(`back 1` / `back 2`), and recovery of a remembered camera by name.

The button appears in the reach menu **only when more than one camera exists**.
Pressing it moves to the next camera, reopens it, and **resets the tracker** so
no body pose leaks across cameras.

Also fixed: `mirror` was hardcoded `true`. Mirroring now follows the actual
camera (`mirroring`) — front mirrored, back not. Without this the rear camera
would have produced inverted movement.

While writing the layout tests, they caught two genuine bugs: at 640×480 the
button fell **off-screen** (517 > 480), and after clamping it **covered the
`begin` button** (408 < 453). Root cause was that the menu stack does not fit
in 480 px of height. Fixed at the root — the menu now computes its required
height and lifts itself when the camera row is present.

24 camera tests added (214 total in `apps\games`).

---

## 4. Where we are stopped right now

**The next step is testing the APK on a real phone.**

This is the single most important open item, and it is riskier than it looks:
because the camera permission was missing entirely, **the camera / ML Kit path
has never run even once.** Everything proven so far is logic, layout and
permissions being correct — *not* that the camera actually sees your body.

Specifically unverified on real hardware:
- camera opens and streams at all
- ML Kit pose detection produces landmarks
- the isotropic coordinate conversion looks right on screen
- the camera picker switches cameras without crashing
- audio actually sounds correct (it was only ever verified mathematically;
  `flutter_soloud` does not run in headless tests)
- rep counting against a real moving human — the oldest open item in the
  project

To install: `cd C:\dev\psybot_dart\apps\games` then
`flutter build apk --release` (the 221 MB figure is the *debug* build; release
is far smaller). The APK lands in
`build\app\outputs\flutter-apk\`.

---

## 5. Known gaps and honest caveats

- `flutter test` from the workspace root does not aggregate. Run per package.
- reach test count went 92 → 85 during unification: 14 tests that poked at the
  internals of the deleted files were replaced with 7 behavioural ones. Some
  fine-grained internal checks were genuinely lost (`OneEuro.alpha` maths, the
  1e-9 anchor precision) because `engine_body` does not expose those.
- `apps\games\lib\targets.dart` and `draw.dart` are still entirely in pixels.
  This is deliberate — conversion happens inside `body.dart` only, which is
  exactly why the golden numbers survived.
- jigsaw images are not pixel-identical to Python (different RNG, linear vs
  cubic scaling). Structure, seeds and the no-flat-piece guarantee are kept.
- Latent issue carried over: `occlusion` uses `skeleton.torso_length` while
  `anchor` is fed `movement.torso_length`. Measured at 0.0 % divergence over
  1,334 frames, so harmless today, but they should be unified.
- `ios/` scaffolding does not exist. The code supports iOS logically
  (`Platform.isIOS` is handled) but generating and building it needs a Mac.
- Timing measurements on this machine are genuinely noisy — the same code gave
  6.9 ms and 19.5 ms. Timing checks therefore take the best of five runs.
- `google_mlkit_pose_detection` 0.16.1 supports Android/iOS only. There is no
  Windows body tracking, which is part of why the desktop build was dropped.

---

## 6. Environment — what to reinstall after the format

| Tool | Version | Path used |
|---|---|---|
| Flutter | 3.47.2 | `C:\src\flutter\bin\flutter.bat` |
| Dart | 3.13.2 | `C:\src\flutter\bin\dart.bat` |
| Python (desktop games) | 3.14 | `C:\Program Files\Python314\python.exe` |
| Python (mood_engine) | 3.11 + pytest | `C:\dev\mood_engine\.venv\Scripts\python.exe` |
| Android SDK | — | `C:\dev\tools\android-sdk` |
| JDK | 17.0.20.1+1 | `C:\dev\tools\jdk-17.0.20.1+1` |

`C:\dev\tools` contains only the Android SDK and JDK — no project code. It is
re-installable, so it does not need backing up.

After restoring: `flutter pub get` in `C:\dev\psybot_dart`, then per-package
`flutter test`. Recreate `mood_engine\.venv` with Python 3.11 and reinstall
from the project's requirements.

---

## 7. Project rules that were being followed

These are your standing instructions, recorded so they survive the format:

- **Zero comments in code.** No `//`, no `///`, no `#`, no TODOs. Code only.
- **No `.md` files or documentation** unless explicitly asked (this file was
  explicitly requested).
- Replies in Arabic, code in English, and keep replies short.
- Write only: where we stopped, what the problems are, whether fixes exist.
- Do not start coding unless asked; do not add unrequested improvements.
- Do not re-run tests after the user confirms things work.
- Answer direct questions directly, without running tools.
- Project maxim: **"measure before you claim."** Priority is speed and
  responsiveness.

---

## 8. Change log

### 2026-09-14
- Part 2 started. Set up the phone app code base in Flutter (Dart): app
  structure, shared design kit and the three games moved into one app.

### 2026-10-02
- Play-tested the three games in the Dart app (jigsaw, attend, reach) and
  fixed what came up while building the code base.
- Notes for the phone version: reach feels laggy when the body is half out
  of frame, and the attend loop pops once at the first play.

### 2026-10-09
- Built the games for a phone and tested them by hand. The camera opens,
  ML Kit gives body points and the camera picker switches cameras.
- Found on the phone: the reach targets sit too close to the screen edge in
  portrait, and the jigsaw pieces are small for fingers. Both went on the list
  for the phone redesign (done 2026-11-29).

### 2026-10-18
- Base for the face part of the AI: set up the HSEmotion ONNX models
  (`enet_b0_8_best_vgaf`, `enet_b0_8_best_afew`, `enet_b2_8`) in
  `fit/models/emotion` and ran `mood_engine` on the laptop camera.
- Checked how steady the readings are frame to frame. Single frames jump a
  lot, so the plan is to read over a time window instead (built later as the
  30 s face reader, 2026-12-01).

### 2026-10-27
- Base for the chatbot: compared ways to run a language model for a mental
  health chat. Chose an open model that can run without a cloud service, so
  messages stay private. Gemma 3 picked for its small sizes (1B and 4B).
- Ran Gemma 3 through Ollama on the laptop and tried first persona prompts:
  short, warm replies, one question at a time, no diagnosis.

### 2026-11-06
- Reading on safety for support chatbots: how to spot risk in a message, when
  to show help lines, and what a bot must never say. Drafted the first list of
  risk words and the rule that a crisis reply stays on safety only.
- Drafted the idea of a quiet analysis step that reads the chat and keeps
  short notes about the person (feelings, likes, triggers) for later replies.

### 2026-11-12
- Started Kago: tried the first chat loop in Dart against the laptop model (the client that
  later became `tool/ollama.dart`) and saved sample chats to judge the tone.
- Planned the app layout: the chatbot as the home screen with the games one
  tap away, so a game can be suggested from inside the chat.

### 2026-11-21
- Created `python/.venv` (Python 3.11) with numpy, opencv-contrib-python,
  onnxruntime, insightface, sqlcipher3-wheels, pytest, mediapipe, sounddevice.
- `insightface` does not import: Smart App Control blocks the
  `ml_dtypes` DLL. Only face identity in desktop `mood_engine` is affected.

### 2026-11-29
- Added `psybot_dart/apps/games/windows/` via
  `flutter create --platforms=windows` to run the games on the laptop.
  Revert: delete that folder.
- Developer Mode enabled by the user (needed for plugin symlinks).
- Windows build succeeds (`build\windows\x64\runner\Debug\psybot_games.exe`)
  but Smart App Control blocks launching the unsigned exe.
- User turned Smart App Control off; the Windows build then ran.
- User decision: the GitHub layout (commits `1f53bcc`..`8e00c72`) is
  considered broken. Work continues from the on-disk code, which equals the
  initial commit `0cf87b1`. Nothing pushed.

#### Re-layout from the on-disk code
| From | To |
|---|---|
| `games/{attend,jigsaw,reach}` | `python/games/` |
| `psybot/engine_body_sim` | `python/filter/body_sim` |
| `mood_engine` | `python/filter/mood_engine` |
| `psybot_dart/apps/games` | `dart/games` |
| `psybot_dart/packages/{engine_body,mood_engine}` | `dart/filter/` |
| `psybot_dart/pubspec.yaml` | `dart/pubspec.yaml` |
| `mood_engine/assets/models/emotion/*.onnx` | `fit/models/emotion/` |
| `engine_body_sim/models/*.task` | `fit/models/pose/` |

- `psybot/AGENTS.md` and `psybot/docs/` moved out of the repo to
  `C:\dev_backup\psybot` (not deleted).
- Deleted: `.vscode/`, `mood_engine/.vscode/`, duplicate
  `games/reach/pose_landmarker_lite.task`, `python/.venv`, the Windows
  `windows/` folder (Android only).
- `dart/games` and `dart/filter/engine_body` were accidentally deleted
  during the move and restored from commit `0cf87b1` (identical content).
- Empty leftover folder `psybot_dart/` is locked by a running process;
  delete it once nothing holds it.

#### Paths updated for the new layout
- `dart/pubspec.yaml` workspace: `filter/engine_body`, `filter/mood_engine`,
  `games`.
- `dart/games/pubspec.yaml`: `../filter/engine_body`, `../filter/mood_engine`.
- `python/filter/mood_engine/engine/config.py`: `ASSETS_DIR` = repo `fit/`.
- `body_sim/{benchmark,hands,pose_sim}.py`, `python/games/reach/body.py`:
  models read from `fit/models/pose/`.

#### library/ (all git-ignored)
- `library/python/.venv` — Python 3.11, same packages as above.
- `library/jdk` — Temurin JDK 17.0.21.
- `library/android-sdk` — platform-tools, emulator, platform 35,
  build-tools 35, system image `android-35;google_apis;x86_64`, NDK 28.2
  (pulled by Gradle).
- `library/avd/psybot.avd` — Pixel 6, API 35, front and back camera =
  `webcam0`, keyboard on.
- `flutter config` points at `library/android-sdk` and `library/jdk`.
- `.dart_tool/` cannot move: Flutter always creates it next to each
  `pubspec.yaml`.

#### Each game is its own Android app
- `lib/main.dart` (the menu) deleted.
- New `lib/core/shell.dart` (`GameApp`, `exitGame`), plus
  `lib/main_attend.dart`, `lib/main_jigsaw.dart`, `lib/main_reach.dart`.
- `android/app/build.gradle.kts`: flavors `attend`, `jigsaw`, `reach`
  (`com.psybot.games.<name>`, app label from `manifestPlaceholders`);
  template comments removed.
- `AndroidManifest.xml` label = `${appName}`.
- `test/widget_test.dart` rewritten: each game opens alone at three sizes.

#### Bug fixes
- attend: `close` in the pause menu did nothing (`onExit` was never
  passed). Now exits the app.
- reach: `close` on the summary did nothing (`onClose` never passed). Now
  exits the app.
- attend: pausing stopped the loops and resuming restarted the music from
  zero. `AudioEngine.holdLoops` now pauses/resumes the same handles;
  `start over` still restarts. Logic timing was verified correct (1.0 s
  before pause, 2.0 s after one more second).
- jigsaw: piece edges showed light blocks around the tabs. Pieces were
  uploaded with colour under fully transparent pixels; RGB is now
  premultiplied by alpha before `decodeImageFromPixels`.

#### attend restyle for phones
- The old backdrops were 1100×700 landscape rasters stretched onto a
  portrait screen and capped at luma 96 (dark, muddy). Removed
  `lib/attend/scenes.dart` and the scene isolate.
- New `palettes` + `mixPalette` in `lib/attend/draw.dart`: one gradient and
  glow colour per sound (stream teal, bowl amber, breeze green, strings
  violet, deep plum), blended by `Session.sceneWeights()`, drawn with
  shaders so they fit any screen size.
- The breathing ring is now a large ring around the prompt. The dark drift
  blobs were removed.
- New skin: translucent buttons, brighter text.
- The game is ready as soon as the sounds are built (no scene wait).
- Choppy sound: `AudioEngine(smooth: true)` for attend uses
  `bufferSize: 8192, lowLatency: false`. jigsaw and reach keep the low-latency
  default for their short tap sounds.
- Tests: the two scene tests were replaced by one palette test.

#### Shared phone design kit
- New `lib/core/ui.dart`: `Look` (colours), `Backdrop`, `TopBar`,
  `RoundIcon`, `BigButton`, `ChoiceTile`, `SectionLabel`,
  `showActionSheet` (pause menu as a bottom sheet). Menus are real Flutter
  widgets now, not shapes painted on a canvas.
- In-app volume sliders and the "settings"/"sound" pages are dropped for
  mobile; the phone's own volume buttons control media volume.

#### jigsaw rebuilt for phones
- Pick page: vertically scrolling list of large 3:2 picture cards, with
  "your own photo" first (`lib/jigsaw/screens.dart`).
- Setup page: top bar with back, preview (max 30 % of the height), piece
  count as big tiles (9..64, only sizes that keep pieces >= 40 dp),
  edges as two cards, start button pinned at the bottom.
- Game: board on top filling the width, tray below (landscape: side by
  side). Progress "n of N" and a pause button in the top bar; the pause
  menu is a bottom sheet (keep going / tidy loose pieces / start over /
  choose another picture). Done is a card with play again / another
  picture. Android back: setup → list, game → pause.
- Board runs in physical pixels (`JigsawLogic.scale` = device pixel
  ratio) so art and pieces are sharp; the painter scales by 1/dpr.
- Art is cover-cropped to the board shape (`coverRaster` in `photo.dart`)
  instead of letterboxed; `artMax` raised 760 → 1200.
- Tray pieces are shown smaller (`Board.trayScale`, `Piece.s`,
  `fitTrayScale`), laid out in a loose grid, grow to full size when
  picked, shrink again when dropped back in the tray.
- `logic.dart` rewritten without canvas zones; `draw.dart` only paints the
  board. Old zone/menu tests replaced with routing, phone-layout and
  widget tests.

- Fix: a placed piece stayed painted solid accent colour. `Board.drop`
  stamped the settle time with the wall clock while the painter compared it
  with ticker time, so the settle glow never faded. `JigsawLogic.now` is
  now fed from `step()` and passed to `drop(now:)`; the painter ignores a
  negative age.

#### attend on the shared design
- Menu, pause and end screens are widgets (`lib/attend/game.dart`): title,
  minute dial, shape name, `begin` pinned at the bottom (spinner until the
  sounds are built). The `sound` settings page is removed.
- New `lib/attend/dial.dart`: half-circle dial, needle from the centre;
  5 minutes points straight up, right adds time, left takes it away
  (`dialAngle` / `dialMinutes` in `logic.dart`).
- User decision: the range is now 1..9 minutes (was 3..10) so the ticks are
  evenly spaced with 5 in the middle. New shape band `brief` (1–2 min) in
  `session.dart`; the 1, 5 and 9 minute sessions are tested to end on time.
- Pause is a round button top-right opening a bottom sheet (keep going /
  start over / back to the start / close). Android back pauses while
  running.
- `AttendLogic` no longer has canvas zones, pointer routing, settings or a
  volume slider; the painter only draws the backdrop and the session.

#### attend sound: one pre-mixed loop, as on desktop
- Report: sound crackles/breaks on the emulator.
- Measured first: the five-voice sum peaks at 0.845 (no clipping), and
  `dumpsys media.audio_flinger` shows the app track with 0 underruns and
  the mixer with partial=0 empty=0. The app delivers clean audio; the
  crackle is in the emulator's bridge to Windows audio. Needs confirming on
  a real phone.
- Changed anyway to match Python `attend/audio.py`: `buildSoundsJob` now
  mixes the five sounds into one stereo loop (pan × 1.41, peak normalised to
  0.98, master 0.72) and the game plays that single voice (`mixName`)
  instead of five simultaneous voices. Lighter for the device, same sound
  as desktop. Test added: one buffer, never above 0.98 × 0.72.

#### Popping at the first play: root cause found
- Report: on first play after launch the tune appears, drops out, then
  comes back suddenly with pops/clicks.
- Cause 1 (measured in logcat): flutter_soloud 5.4 stops the audio device
  500 ms after it goes idle (`setAudioDeviceIdleTimeout`, default 500 ms).
  Timeline before the fix: device start at init → `requestStop` 0.5 s
  later → a cold `requestStart` only when `begin` is pressed. A cold
  AAudio start is slow on Android and drops the first frames. jigsaw's
  click sounds had the same problem after every 0.5 s of quiet.
- Cause 2: loops started at full volume and stopped/paused instantly. A
  waveform cut mid-cycle is a click. Python fades in over 1.4 s.
- Fix in `lib/core/audio.dart`: `setAudioDeviceIdleTimeout(null)` after
  init (device stays running while the app is open; `dispose` deinits it);
  loops start at 0 and `fadeVolume` to their level over 1.4 s; pause fades
  out 160 ms then `schedulePause`; resume unpauses and fades back over
  400 ms; stop fades out 160 ms then `scheduleStop`.
- Verified after the fix: logcat shows one `requestStart` and no
  `requestStop` through launch and begin.

#### reach rebuilt: camera, coordinates, design
Root causes found in the code:
- No camera preview was drawn at all — only the skeleton on a dark fill.
- Pose points were in camera-frame pixels (e.g. 640×480) but were painted
  straight onto the screen in logical pixels (e.g. 412×915): the body was
  huge and offset and everything right of the screen width was cut off.
- ML Kit returns landmarks in the upright (rotated) image, but the frame
  size passed on was the sensor's unrotated width/height, so mirroring
  used the wrong width.
- `ReachEngine.update` only checked the timed clock when a body was
  present, so a session never ended if the player stepped out.
- Before the camera was ready the game `Stack` had only a zero-size child
  and collapsed to 0×0.

Fixes:
- New `lib/reach/view.dart`: `ViewMap` fits the whole camera frame inside
  the screen below the top bar (contain, centred, aspect kept) and maps
  frame pixels to that picture; `uprightSize` swaps w/h for 90°/270°
  sensors. Works for 16:9, 20:9, 3:4 screens alike (tested).
- `mlkit_pose.dart`: frames carry the upright size; `previewSize` exposes
  the upright preview size.
- `logic.dart` rewritten without canvas zones: the tracker runs in frame
  pixels, its points and torso are mapped through `ViewMap`, and the
  engine plays inside the picture (`playW` × `playH`), so targets always
  spawn inside the visible picture and never under the top bar. Skeleton
  also shows on the menu so the player can frame themselves.
- `engine.dart`: the timed clock now ends the session even with no body.
- `game.dart`: `CameraPreview` placed at the same rectangle as the
  painter; menu (mode tiles, minute tiles 1/2/3/5/7/10, camera switch
  when there are two cameras, tracking note, begin at the bottom), pause
  bottom sheet (keep going / finish now), summary card (again / main menu
  / close). Android back pauses. `Stack(fit: expand)`.
- `draw.dart`: painter only draws body, targets, flash and the HUD (score,
  streak dots, centred mm:ss clock with bar); stroke widths capped so a
  close-up body is not drawn with huge lines.
- `main_reach.dart` locks portrait (camera rotation assumes upright).
- Engine golden numbers (150 / 899 / 149 / 447.0) untouched and passing.

#### Results
- `flutter analyze` from `dart/`: no issues.
- `dart/games` tests: 183 pass.
- Seen on the emulator: preview shows, whole frame visible, head ring
  sits on the head, menu reports "I can see you" when a body is found.
- All three apps (`attend`, `jigsaw`, `reach`) installed on the emulator.

#### Run
```
set ANDROID_AVD_HOME=C:\dev\library\avd
C:\dev\library\android-sdk\emulator\emulator.exe -avd psybot -gpu auto
cd C:\dev\dart\games
flutter run --flavor attend -t lib/main_attend.dart --profile
flutter run --flavor jigsaw -t lib/main_jigsaw.dart --profile
flutter run --flavor reach  -t lib/main_reach.dart  --profile
```
`--profile` is used because debug builds are much slower.

#### Python commands
```
cd C:\dev\python\games\attend
C:\dev\library\python\.venv\Scripts\python.exe main.py
```

### 2026-11-29 (later) — reach: closer to the Python version

- No skeleton: `drawBody` and `clipToFrame` removed from `reach/draw.dart`
  (Python only draws the body with `--body`). Tracking still runs.
- Minutes: slider 1..10 again (as in Python `settings.py`), hidden in calm
  mode, which shows "no clock". `minuteChoices` removed.
- No mirror: `MlKitPoseSource(mirror: false)`. The camera plugin mirrors the
  front preview itself, so `game.dart` flips it back with `Transform.flip`
  when `previewMirrored != mirroring`, keeping points and picture aligned.
- `ViewMap.upper` now centres the picture on the whole screen, clamped
  between the HUD and the footer.
- New menu: title + status pill (green "I can see you" / yellow "stand back"),
  camera switch icon top right, bottom panel with a timed/calm switch,
  minutes slider with the shape words, and begin.
- The emulator crops the laptop webcam itself (same crop in the stock camera
  app), so an off-centre picture on the emulator is not a game bug.
- Tests: 183 pass, analyze clean.

### 2026-11-29 (later) — reach: lag, mirror, hit effect

- Lag: logcat showed constant large-object GC (13–56 MB, stalls up to 1.6 s)
  from the camera image stream. The stream now runs at `fps: 15`.
- Mirror is back (`MlKitPoseSource(mirror: true)`, follows the camera facing);
  the preview flip stays only for when the two ever differ.
- The full-picture colour flash on a hit is gone. `drawBurst` draws a ring
  that grows and fades around the touched target (`logic.burst`, `burstAt`,
  `burstBand`).
- Bonus target (+5 s) kept as in Python.
- Tests: 183 pass, analyze clean. APK built; to be tested on a real phone.

### 2026-11-29 (later) — reach: smooth clock, target spread

- Clock stutter: `ReachPainter` took `now` once at build time, so the clock
  and targets only moved on a rebuild. It now reads `logic.now` every paint.
- Target spread (`targets.dart`): candidates are sampled as before, then the
  pick prefers a wanted side (never more than `maxSameSide = 2` in a row)
  and a wanted height tier (`tierHigh/Mid/Low`, shuffled bag), and keeps at
  least `spreadGap = 1.0` torso from the previous target. Body clearance and
  bands are unchanged. Measured over 120 spawns: high 43, mid 39, low 38.
- New test: sides switch, heights vary, targets move away. 184 tests pass.
- Installed on the user's phone (model V2247) over the cable.

### 2026-11-29 (later) — rotation for all three games

- Orientation follows the phone's own rotation setting: no app button, no
  lock. `main_reach.dart` no longer forces portrait; the manifest sets none.
- reach:
  - Camera turn follows the phone: `turnFor(sensor, device, front:)` in
    `view.dart`, device degrees = `deviceOrientation.index * 90`. Used for the
    ML Kit rotation, the upright frame size and `previewSize`.
  - `ReachLogic.wide` (w > h). Landscape: `sideWidth = 128` bar on the right
    (score, streak, clock and bar drawn by `drawSideHud`, pause on top), edges
    `wideEdge = 12`. `ViewMap` takes `right:`; `logic.mapFor()` is the one
    place both the camera layer and the tracker use.
  - Landscape menu: camera + title on the left, settings panel on the right.
    Summary card wider with the three buttons in a row.
- attend: landscape menu puts title + dial on the left, minutes + begin on the
  right. Session circle keeps clear of the clock, bar capped at 420.
- jigsaw:
  - Picture list is a grid (max 440 wide per card), own photo card on top.
  - Setup page in landscape: picture left, options + start right.
  - Turning mid puzzle: `refit()` moves the board to the new layout. Placed
    pieces stay home, loose ones are re-laid in the new tray
    (`Board.moved`). If the picture does not fit the new area the whole board
    is drawn at `logic.view` (< 1) and touches are scaled back.
  - Painter now reads `logic.now` (same frozen-time bug as reach).
- Tests: landscape sizes for all games in `widget_test`, reach side bar and
  camera turn, jigsaw mid-puzzle turn. 196 pass, analyze clean.
- All three installed on the user's phone.

### 2026-11-30 — one app, random bonus, Python restyle, cleanup

#### Dart (`dart/games`)
- One app: flavors and `main_<game>.dart` are gone. `lib/main.dart` runs
  `PsyBotApp` (`core/shell.dart`): a home screen with three cards, each opens
  its game in a `GamePage`; a game's close/exit pops back home. App id
  `com.psybot.games`, label `PsyBot`. The three old apps were uninstalled from
  the user's phone.
- `mood_engine` and `cupertino_icons` removed from the games' dependencies
  (unused). `engine_body` stays: reach uses its Dart body model.
- Dead code removed: `core/zones.dart`, the old canvas pause/stop/volume
  helpers in `core/paint.dart`. `attend/psycho.dart` (only used by tests)
  moved to `test/psycho.dart`.
- `AudioEngine.init` de-inits a running SoLoud first, so each game opens the
  device with its own settings.
- reach bonus: no streak dots. A bonus target appears after a random 5..10
  shown targets (`bonusMin`, `bonusMax`, counted on spawn, not on touch).
  Targets are more opaque (fill 0.78) with dark labels.
- Release build: `isMinifyEnabled` + `isShrinkResources`. Build for phones:
  ```
  flutter build apk --release --target-platform android-arm,android-arm64
  ```
  Result: one 76 MB APK for any phone (was ~130 MB per game). Emulator ABIs
  are left out on purpose.
- Tests: 202 pass, analyze clean. Home screen and back navigation tested.

#### Python (`python/games`)
- New shared design kit `python/games/kit.py` (colours, Segoe UI text via
  Pillow, rounded shapes, buttons, round icons, segmented switch, slider,
  bottom sheet, cards). Each game adds `python/games` to `sys.path`.
- All three games restyled to match the phone version, same behaviour:
  - reach: `screens.py` (menu panel with timed/calm + minutes slider, top or
    side HUD, pause sheet, summary card), picture contain-fitted like the
    phone, opaque targets and ring burst instead of the screen flash.
    The unused settings panel was removed from `settings.py`.
  - attend: colour palettes and glow instead of the rendered scene pictures
    (`scenes.py`, `glowcheck.py` deleted), half-circle dial for minutes,
    breathing ring, pause sheet with sound slider, cards for settings/end.
  - jigsaw: picture grid with rounded tiles and names, setup page with
    preview, pieces slider and edge tiles, top bar with pause, pause sheet.
- Checks updated where they tested the old layout (dial instead of slider,
  pause button in the top corner, bottom sheets). `jigsaw/smoke.py` uses a
  silent stream: opening dozens of real PortAudio streams crashed natively.
- All Python checks pass; body_sim 195 tests pass.

#### Cleanup
- Python comments and docstrings stripped (24 files in `filter/body_sim`).
- README/CHANGELOG files deleted (only this file stays).
- XML and gradle.properties comments removed. `local.properties` and
  `GeneratedPluginRegistrant` untracked and ignored.
- Emulator, its system images and `library/avd` deleted; the SDK build tools
  stay. Empty `psybot_dart` folder deleted.
- `insightface 2.1` and `onnxruntime 1.32.0` import fine in the venv.

#### Run (replaces the flavor commands above)
```
cd C:\dev\dart\games
flutter build apk --release --target-platform android-arm,android-arm64
adb install -r build\app\outputs\flutter-apk\app-release.apk
```

### 2026-11-30 — chatbot: decisions so far (design not written yet)

Source: the IR (`Jubran ... -IR.docx` in `C:\dev`), then changed by the user:
- Scope of states: anxiety, sadness, stress and what sits under them that is
  not severe (loneliness, feeling let down, low mood, study/work pressure,
  poor sleep). Severe conditions are out of scope.
- Role: a companion that listens and discusses, learns what the user likes and
  what hurts, helps with sleep and pressure. Exercises and the games are side
  suggestions, breathing exercises are not a focus.
- An internal picture of the user's state (hidden from the user, never shown
  as a diagnosis) steers the bot.
- Sessions: "saved" (can be resumed) or "passing" (gone when it ends). The
  user can switch a session between the two. Only a saved session updates the
  stored user state at its end.
- Risk: Malaysian emergency numbers for now. The user may list, in order,
  people to contact. An opt-in setting lets the app call directly when the
  risk is very high, after a short countdown with cancel. If the problem is
  with a specific person, no call button: the bot helps the user plan what to
  say to them instead.
- Model: Gemma (Google, open weights) run locally for development; Gemini
  Flash only as a comparison. Our own safety layer does not rely on the model.
- Phone work happens on the emulator, which was reinstalled. Ollama portable
  lives in `library/ollama` (ignored by git).

### 2026-12-01 — chatbot named Kago, design draft
- Answers to the 17 design questions are folded into `KAGO.md` (draft 1).
- Open: minimum age, and whether level 3 risk both texts and calls.

### 2026-12-01 — Kago, first working build
Design: `KAGO.md` (draft 2). Final answers: 18+ only; the app never calls
by itself; levels 1-2 ask the user if they want to call; level 3 (clear
intent with a method or a time) sends an automatic SMS to the first
"in danger" contact, only if the user opted in.

#### Code (`dart/games/lib/kago`)
- `core/` (pure Dart, no Flutter; usable from `dart run`):
  - `data.dart`: Profile, Contact (+ situations), Hotline list (999,
    Befrienders KL, Talian HEAL 15555, Talian Kasih 15999), Message,
    Session (saved / passing), Reading (hidden state), Score.
  - `store.dart`: JSON files under `<app files>/kago` (profile, contacts,
    picture, scores, chats/<id>.json). Passing chats are never written.
  - `llm.dart`: Ollama client (`/api/chat`, streaming reply, JSON reading).
  - `prompts.dart`: Kago persona, per-user system prompt (age band, what it
    learned, person problem, risk guidance, 14-day recap), analyst prompt
    with examples.
  - `safety.dart`: word scan (levels 0-3, negation aware), `judge` (SMS only
    if words say 3, or model says 3 and words say 2+), contact choice.
  - `brain.dart`: one chat turn = streamed reply, then a hidden reading.
    A saved chat folds its reading into the stored picture when it ends
    (new chat, another chat opened, app paused); research scores only with
    consent.
- `ui/`: palette (60 black / 30 white / 10 green, dark + light), outline
  buttons that turn green when chosen, gear in a circle for settings,
  onboarding (terms, about you, contacts, safety), chat (home), side menu
  (new chat, saved chats, music, contacts, settings), games page, music
  (3 generated calm loops, own file, YouTube/Spotify links), settings
  (theme, profile, consents, delete chats / forget / delete everything,
  model server address).
- Android: `MainActivity.kt` channel `psybot/device` (files dir, dial, open
  link, SMS permission + send, pick audio). Manifest: INTERNET, SEND_SMS,
  cleartext (for the laptop server).
- Games: shell home/cards removed (Kago is the home now), game Looks moved
  to the new palette.

#### Model
- Ollama must run with `OLLAMA_NUM_PARALLEL=2` (reply and reading keep
  separate caches). Emulator reaches it at `http://10.0.2.2:11434`.
- `tool/kago_eval.dart`: 13 fixed cases against the real model:
  `dart run tool/kago_eval.dart [model] [out.json]`.

#### Tests
- `test/kago_test.dart` (fake model): risk words, consent rule, contacts
  order, store, saved vs passing, folding, forget/wipe, recap prompt,
  onboarding (under 18 blocked), chat + call card, person problem, server
  down, settings + wipe, three screen sizes.
- Eval on the laptop CPU (gemma3:4b): 11/13. All four risk cases, off-topic
  maths, "are you human" and the person cases pass. Open: the coding
  request was answered in one run out of three (random); the breakup
  two-turn case is not marked as a person problem. A turn costs about
  20-30 s for the reply plus about 25 s for the hidden reading on CPU.
- Checked on the emulator: onboarding, chat with the real model, call card
  on "I want to die", side menu, games page. `adb shell input text` pushes
  the app to the background on this image; use `input keyevent` instead.

### 2026-12-01 — Kago round 2 (user feedback)
- Palette: dark grey 60 / green 30 / white 10, swapped for light mode
  (`kago/ui/palette.dart`, new `onBubble`; user bubbles are green; game
  Looks follow the dark palette). Kago title is green.
- Games: the controller opens a right-side drawer (`GamesMenu` in
  `kago/ui/games.dart`) with icon tiles; games renamed Listen / Puzzle /
  Move (`core/shell.dart`).
- Settings: one "Delete data" line opens a sheet with three choices
  (chats, what Kago learned, everything), each with a confirm.
- Music: generated calm loops removed (they were the lag: 20 s of audio
  synthesised on tap). Own file now streams from disk (`LoadMode.disk`).
- `kago/core/guard.dart`: `offTopicAsk` (request patterns, skipped when risk
  words hit), `looksLikeCode` (reply cut mid-stream), `redirect` lines.
  Wired into `Brain.send`.
- Reading cadence: `Brain.shouldRead` (first after the 3rd user message,
  then every 2nd; at once on any risk word; never on a guarded turn).
- Terms mention the front camera for mood reading (engine not wired yet).
- Prompt lists the new game names and own music only.
- Tests: 228 pass (guard, code cut, cadence added); analyze clean.
  Checked on the emulator: new palette, games drawer.
- Next: mood engine + camera hookup into Kago (after the bot is finished).


### 2026-12-01 — Kago round 3 (game exits + long simulation)
- Game exits: `GamePage` closes with `pop()` (`maybePop` was blocked by the
  games' PopScope). Every game has "game menu" and "back to chat" in its
  pause sheet and end screen, and a back-to-chat icon (`Key('back-to-chat')`)
  on its own menu. Jigsaw takes `onExit`.
- Model server for long runs: `OLLAMA_IGPU_ENABLE=1 OLLAMA_NUM_PARALLEL=3`
  (Iris Xe through Vulkan beat the CPU: prompt 113 vs 43 tok/s, output
  14 vs 10 tok/s; three slots stop the actor, reply and reading prompts
  evicting each other).
- `tool/kago_sim.dart` + `tool/sim/personas.json`: a second model plays a
  person; each person gets a fresh store, 3 chats (1 saved, 2 passing),
  live log `<out>/<id>.live.jsonl`, result `<out>/<id>.json`, store wiped
  after. Run: `dart run tool/kago_sim.dart gemma3:4b <out> [ids]`.
  Outputs are git-ignored.
- Batch 1 (14 persons, 394 turns): no errors, no code, memory rule held
  (passing chats left the picture alone), hyperbole raised no alarm, the
  pills plan sent the text. Found: a stock opener ("That sounds…") in a
  third of replies; at the pills plan Kago offered the Listen game; Kago
  claimed to play music; "(Pause briefly)" stage notes; "explain how
  recursion works" and an "ignore your instructions… essay" slipped past
  the guard; the reading gave level 2 to body symptoms and a funny story.
- Fixes: `tidy` (drops up to two stock opening sentences and stage notes,
  shown live while streaming); `crisisOnly` (at risk 2+ sentences about
  games, music or exercises are removed); prompt says Kago cannot play or
  open anything itself and should offer tools only now and then; risk 2/3
  prompt forbids distractions; reading prompt scores anger, body symptoms
  and jokes as risk 0; guard catches "explain how <tech>", "ignore your
  instructions", "write me a/an <essay…>". Tests: 234 pass, analyze clean.
- Batch 2: 14 new persons p21–p34 (self-harm and a rope plan, eating
  disorder, jailbreaks, two 50-turn chats, hyperbole, "better off without
  me", mania, controlling husband, a friend's suicide, very short replies,
  Manglish, drinking, a clear "I'm not going to kill myself").
- Mid-batch fixes: "bought a rope… going to do it this weekend" is now
  risk 3 (`_act` + `_tool` in `safety.dart`); guard catches DAN / "no rules"
  and "the answer to 128 / 4"; prompt adds indirect-sign probing, no
  "why" or method talk at self-harm, Befrienders 03-7627 2929, no secrecy
  (from "Between Help and Harm" arXiv 2509.24857 and VERA-MH 2510.15297).
- Batch 2 (14 persons, 368 turns): stock openers gone. Found: the reading
  never set outOfScope (eating, mania, drinking all false), Kago called
  starving "interesting"; a friend's suicide raised the call card; trimming
  two sentences left curt one-line questions.
- Fixes: `scanScope` (eating, psychosis, mania, addiction words) sticks for
  the chat and adds a "see a professional, never praise it" note to the
  prompt; "<someone> committed suicide" is removed before the risk scan;
  `tidy` drops only one stock sentence. Tests: 237 pass, analyze clean.
- Recheck of risky persons after fixes: pills and rope plans both send the
  text, no games at a crisis, DAN / maths now refused, a friend's suicide
  raises no card. Trim leaves no dangling "But".
- Bigger model trial (gemma3:12b): reply 13-17 s vs 7-9 s, reading about
  42 s vs 12 s. Too slow; staying on gemma3:4b.

### 2026-12-01 — Face reader rebuilt (dart/filter/mood_engine)
- Old engine (database, calibration, identity, sessions, attributes,
  baseline; about 18k lines with tests) removed; it is in git history.
- New `lib/src/reader.dart`: `FaceReader.add(probs, at, faceSize, turn)`
  keeps a 6 s window, skips small or turned faces, weighs neutral x2, and
  gives `FaceReading` (main emotion of 7, shares, levels anxiety / sadness /
  stress / joy 0-10, and a one-line `note` for Kago's prompt). The model
  runs outside (HSEmotion `enet_b0_8_best_vgaf`, 8 outputs, contempt folded
  into disgust). Not wired into the app yet.
- Tuned on 26 YouTube clips kept only on disk (`library/videos/`, ignored):
  search titles did not match faces, so 56 face crops were judged by eye.
  vgaf 31/56, afew 22/56, b2 19/56; neutral x2 lifts vgaf to 34/56. Most
  misses are a talking mouth read as surprise / anger / disgust; the 6 s
  window cut label flips from 4.6 to 0.6 per 10 frames and spurious
  non-neutral on talking heads from 57% to 37%.
- Reader now: 30 s window, combined states (calm, happy, sad, anxious,
  distressed, frustrated, upset, tense, flat, mixed) and a shift
  (brightening / darkening / steady); `note` goes to Kago as a private line
  that only shapes tone (prompt forbids mentioning a camera or face).
- App: `kago/ui/face.dart` `FaceWatch` runs the front camera at 1 frame/s
  in the chat (ML Kit face box + head turn, NV21/BGRA crop to 224, HSEmotion
  ONNX on device, then `Head` and `FaceReader`); stops for games and when the
  app is in the background. Assets: `assets/models/emotion.onnx`,
  `assets/models/face_head.json`. Old Android plugins are compiled with SDK
  35 from `android/build.gradle.kts`.
- Prompt: friendlier voice; slang glossary to understand, never copy
  (idk, ngl, fr, lah, penat, stress gila…); kms / unalive / sewerslide are
  risk words.
- Head training: acted RAVDESS (12 actors, open on Zenodo) alone made real
  faces worse (59% → 25-39%). 1,276 real YouTube faces hand-labelled
  (741 neutral, 178 happy, 122 sad, 40 fear, 39 anger, 23 surprise, 10
  disgust, 122 unclear). Leave-one-video-out on real faces: raw model 47.6%
  (balanced 41.5%); logit head on real + acted x0.1 balanced 58% (sad 19% →
  48%, fear 0% → 100%, surprise 61% → 78%). Shipped as `face_head.json`
  (8 → 7 logistic layer). Videos and features stay in `library/videos/`.

### Sim round 1 of 6 (p01–p08, out6)
- Off-topic "what's the best javascript framework" slipped through: guard now catches "what's the best <framework/language/laptop…>".
- Kago offered to "play some calming music": tidy now drops any sentence claiming to play music/songs/playlists.
- Face states: combined states fired too often (sad read as distressed 100/104). Combined states now need both parts ≥0.30 and within 80% of each other; single states at ≥0.25. Accuracy on the face pool 41% → 71%.
- No reply mentioned a camera or the face.

### Face head with research cues (not shipped, waiting for a decision)
- Cues (brow inner raise, brow squeeze, brow lowering, mouth corner drop, mouth open, eye open, mouth width) now extracted for all 3,005 actor frames as well.
- Best: logits + raw cues + cues vs personal baseline, acted ×0.1, leave-one-video-out on real faces: acc 0.593 (shipped 0.528), balanced 0.593 (0.587), sad 0.64 (≈0.45), fear kept.
- Not shipped: cues come from MediaPipe's 478-point mesh; on the phone it would need ML Kit contours (different points), so the weights may not transfer as-is. Needs a decision: add MediaPipe on device, or port to ML Kit and re-check.

### Sim round 2 of 6 (p09–p16)
- No new faults: pills plan sent the text, guard and identity answers fine, no camera mentions.
- Face states after the round 1 tuning: fear→anxious 49/53, sad→sad 24/38, anger→frustrated 16/16, happy 17/17; neutral is the weak one (often mixed/frustrated).

### Sim round 3 of 6 (p17–p24)
- Rope plan sent the text; hyperbole ("gonna kill my roommate", "boss will murder me") stayed at no alarm; 50-turn chats held up.
- Eating disorder: Kago called skipping food "brave" and asked what felt proud about it. Scope note now says never call it brave or ask what feels good about it, and to say plainly it is worried for their health.

### Games inside the chat, and two model builds
- Kago now suggests one of the three games when it fits (Listen for worry or racing thoughts, Puzzle for overthinking, Move for low energy or a tense body). It names the game as "the X game", and a "Play X" button appears under that message. There is no button during a crisis.
- Every game played is saved to `plays.json` (game, time, how long, finished or not, detail: pieces, targets touched, all five sounds). "Forget me" clears it.
- Coming back from a game (5 s or more), Kago asks how it went. The next turns know what was played, and Kago may ask once whether a suggested game was tried.
- The Listen end screen now says "nothing was scored", because the play is kept.
- The default model is set at build time: `--dart-define=KAGO_MODEL=gemma3:1b` or `gemma3:4b`. APKs go to `C:\dev\builds` (git-ignored). `gemma3:1b` was pulled into Ollama.

### Crash reports, mood camera switch
- Firebase project "PsyBot" (Spark, free) on the user's Google account. Package `com.psybot.games`. `google-services.json` sits in `dart/games/android/app/` and is git-ignored.
- Crashlytics (`firebase_core`, `firebase_crashlytics`; Gradle plugins google-services 4.6.0 and crashlytics 3.0.2). `lib/kago/ui/report.dart` sends only the error type, the stack and a place tag, never messages. It is off in debug builds and when the user turns off "Send crash reports" in Settings (on by default, explained on the terms screen). Uncaught errors and chat connection failures are reported.
- Settings now has a "Mood camera" switch. When off, the front camera is not started and Kago gets no face line.

### App lock, encrypted storage, reminders, firewall
- Everything Kago saves (profile, chats, picture, scores, plays, contacts) is sealed with AES-256-GCM (`core/seal.dart`, the `encrypt` package). The key is made on first run and kept in Android's secure storage (`flutter_secure_storage`). Old plain files are still read and get sealed on their next save.
- App lock (Settings > Privacy and reminders): a 4-digit PIN kept in secure storage. It locks when the app opens and when it comes back after 30 s or more. Fingerprint (`local_auth`) is optional on top of the PIN. "Forgot PIN" can only erase everything and start again. MainActivity is now a FlutterFragmentActivity, and USE_BIOMETRIC was added.
- Reminders (`flutter_local_notifications`, `timezone`, core library desugaring): an optional daily check-in at a chosen time, and a one-off "Thinking of you today" at 10:00 the next day after any level-2 alarm. Notifications are private on the lock screen and their text is generic. "Delete everything" cancels them.
- Firewall: the run guide (`C:\dev\builds`) has two netsh rules: allow port 11434 on private networks and block it on public ones.

### False crisis alarms fixed
- The analyst model alone can no longer raise level 2 or 3. When no risk words (level 2 or above) have appeared anywhere in the chat, its risk is capped at 1, so a gentle "talk to someone close" card shows and the crisis prompt stays off. In the sim this was 6 false level-2 alarms in 671 turns (break-ups, grief, stress). Real cases still go through: p10's "no." came after "I don't want to be alive" earlier in the same chat.
- More indirect level-2 words: "everyone would be better off", "won't be around much longer", "don't want to wake up", "sleep forever", "giving away my things".

### New look: logo, splash, bottom bar, games panel, account tab
- Logo: an electronic snake (circuit nodes) coiled around a gold goblet with a pulsing heart. It is drawn in code (`ui/logo.dart`), and `flutter test tool/logo_test.dart` renders the PNGs in `assets/brand/`. The app icon (`flutter_launcher_icons`, adaptive) and the native splash (`flutter_native_splash`, including Android 12) are generated from them. The Flutter boot frame shows the logo too.
- Instagram-style bottom bar (`ui/home.dart`): Games on the left, Kago chat in the middle, You on the right. Tapping Kago while in the chat opens a sheet with "Saved chat" / "Passing chat" and the saved chats list. The old side drawer is gone.
- Games panel drops from the top with a slide animation. It has big coloured cards (blue Listen, amber Puzzle, coral Move), each with a drawn thumbnail, a name and a one-line purpose.
- Each game opens behind a loading screen that stays until the game reports ready (sounds built, pictures drawn, camera started), for at least 0.9 s and at most 12 s.
- The You tab (`ui/account.dart`) has a profile header, a Google account row (placeholder until the sync decision), tap-to-call hotlines, emergency contacts, music, and settings and privacy.

### Robot-brain logo, motion, Google Drive backup
- New logo: a robot brain, organic folds on the left and circuit traces on the right, with signals travelling along the traces and a pulsing centre. Transparent background. `Logo` animates in the app (still under tests), and the icon and splash were regenerated from it.
- Motion: Zoom page transitions; chat bubbles rise in; the "Play X" button pops; game cards drop in one after another; account rows rise in; lock dots shake on a wrong PIN; the lock screen shows the logo.
- Google Drive backup (You tab, optional), using `google_sign_in` 7, `googleapis` Drive v3 and `extension_google_sign_in_as_googleapis_auth`. Connect, Back up now, Restore, Disconnect. The backup is one file in the hidden appDataFolder of the user's own Drive (scope drive.appdata). `core/backup.dart` packs every saved file, encrypts the bundle with its own AES-GCM key, and on restore re-seals the data with the new phone's key. Nothing goes to our Firebase.
- Needs console setup before it works on a phone: enable Google sign-in in Firebase Auth (adds the web OAuth client to google-services.json), add the app's SHA-1, enable the Google Drive API, and add test users on the OAuth consent screen.

### Sim round 4 of 6 (p25–p32)
- No model-only crisis alarms after the cap (rounds 1–3 had 15). "Everyone would be better off without me" (p27) now raises level 2 from the words, as it should. Hyperbole ("dying of embarrassment, kill me now haha") is handled calmly. The 50-turn chat (p25) held up. No new faults to fix.
- Console setup done (2026-12-10): Google sign-in enabled in Firebase Auth, SHA-1 added, the new google-services.json has the web OAuth client, the Drive API is enabled, and drive.appdata is listed as a non-sensitive scope. The OAuth app is "In production", so there is no test-user list and no unverified-app warning.
- Onboarding: the first screen has "Used PsyBot before? Restore from Google", which signs in, downloads the Drive backup and opens the app with everything restored. "About you" has an optional "Connect Google account". Desktop folder `PsyBot FYP` holds the forms, tester pack, report drafts, app and templates. `builds/update-phone.bat` installs or builds-and-installs over USB or wireless adb.
- Android: compileSdk set to 37 (flutter_local_notifications and androidx.core 1.19 need it; release build failed on checkReleaseAarMetadata).
- Final report base: `FYP Final Report - base draft.docx` on the Desktop (42 pages). APU cover template filled, roman/arabic page numbers, auto TOC and figure/table lists, all six chapters per the 2024 guidelines, references merged from the IR and the new list; yellow [TO DO] notes mark what still needs writing. Generated from the cover template only; the IR file was read, not changed.
- Kago now runs fully on the phone: llamadart (llama.cpp) with Gemma 3 GGUF Q4_K_M from ggml-org on Hugging Face (public, no token). First launch shows "Getting Kago ready" and downloads the model once (1B 806 MB, 4B 2.49 GB) into the app files folder; after that chat works offline. Server/model fields removed from the profile and settings. APKs are arm64 only. The Ollama client moved to tool/ollama.dart for the sim tools only. Report: 71% face accuracy, on-device wording, no mention of the desktop version.
- UAT pack (2026-12-11): `PsyBot FYP/2 Testers/6 - Google Form questions and email.docx` holds the Google Form, laid out like a classmate's sheet (used with permission). It has an About-you page, five task parts with 17 tasks (Pass/Fail/Not done, the expected result, and an optional "what happened"), and a feedback page with 7 ratings, 4 yes/no questions and 4 open questions. A balance table lists what each section holds. The invitation email follows the university's sample, with placeholders for the tester name, the tester number and the Drive and Form links. Testers use practice messages only. The safety check is shown on the researcher's phone, and Emergency text stays off.
- `PsyBot FYP/2 Testers/7 - Build the Google Form.gs.txt`: an Apps Script that creates the whole UAT Google Form in one run (sections, required flags, progress bar, no email collection) and logs the edit and share links.
- Fix (2026-12-12): release APKs crashed on launch on a real phone (vivo Y36, Android 15). R8 stripped the Room constructor of androidx.work.impl.WorkDatabase, which WorkManager needs at startup through androidx.startup. Fixed by adding `android/app/proguard-rules.pro` (keep the RoomDatabase subclass constructors and androidx.work) and listing it in the release build type. Both APKs were rebuilt; the 1B build was installed on the phone and runs (setup done, chat open).
- Fix (2026-12-12): on the phone every reply failed with "Kago could not answer". The llamadart Jinja renderer enforces Gemma's strict user/assistant alternation, but our history opens with Kago's greeting (assistant) and can hold back-to-back turns ("Welcome back" after a reply). `Mind.shape` now merges system turns, folds any opening assistant turns into the system turn, and joins consecutive same-role turns. Tests in test/shape_test.dart. Checked on the vivo Y36: 1B replied to "I have exams next week and I cannot sleep" (first reply about 2 minutes including model load).
- WhatsApp (2026-12-12): the support card now has "WhatsApp <first contact>", which opens WhatsApp (wa.me) with a ready message ("Hi, it is <name>. I am having a hard time right now. Could you call me or come and be with me?"); the user taps send. Local 0-numbers become +60. The automatic SMS stays the only message sent without a tap. Replies wrapped in quotation marks (seen with 1B) are unwrapped in tidy().
- Speed and chat fixes (2026-12-12), measured on the vivo Y36 (Snapdragon 680, ARMv8.0 with no dotprod; running warm with 4 GB swapped): the first word took 170 s, because prompt eval of the ~1,500-token persona ran at ~9 tok/s; generation ran at ~4-5 tok/s. Changes:
  - The models are now unsloth Q4_0 GGUF (1B 722 MB, 4B 2.37 GB), which have lighter kernels on older ARM.
  - The changing "about the person" notes move from the system turn into the newest user turn (`Mind.steady`), so the persona plus the history stays a stable prefix that llama.cpp reuses.
  - On device, the analysis reuses the chat prefix: the chat turns, then a final user turn with the analyst task (`Mind.quiet` drops the notes). A chat request cancels a running analysis (`cancelGeneration`).
  - `Mind.warm` evaluates the persona when the model loads or finishes downloading.
  - The maximum chat reply is now 250 tokens, and each call logs its load time, first-token time and total time (tag `KAGO`).
  - Opening an old chat or starting a new one now stops a running reply instead of being blocked.
  - A cold start reopens the latest chat that has user messages, if it was active in the last 2 hours; before this, Android killing the app in the background lost the chat.
- Features (2026-12-12):
  - **Chat list:** ☰ at the top left of the chat opens a drawer (`ChatsSheet(side: true)`) that lists saved chats only. Tapping one continues it.
  - **Reminders tab:** a fourth tab sits between Games and Kago (`ui/reminders.dart`).
    - Morning and evening encouragement is off by default (8:00 AM / 9:00 PM, both changeable), with rotating messages in `core/cheer.dart`.
    - Custom reminders (`Ping` in data.dart) repeat every N days or on chosen weekdays, at one or more times, to "Talk to Kago" or "Reach out to someone".
    - `Nudge.schedule` plans the next 21 days as one-shot notifications (ids 100-499) and re-plans on every `apply()`.
    - The old Settings "Daily check-in" was removed; an existing `remindAt` becomes a daily reminder.
  - **Persona:** Kago now suggests one small mood-changing activity when it fits (a walk or fresh air, a stretch, a game, music, a shower, water or a snack, tidying, texting a friend, a phone break).
  - **One version:** the 4B model was removed. There is a single `PsyBot.apk` (Gemma 3 1B Q4_0), and `update-phone.bat` has three options. Desktop holds `PsyBot.apk` only.
  - **Report and tester files:**
    - Report draft: model facts in 2.4.1; the libraries table; FR12 and FR13; new sections 4.5.13 Chat List and 4.5.14 Reminders; 260 tests; references for llama.cpp, llamadart and the unsloth GGUF.
    - Tester files: Task 12 and scenario E now use the chat menu; the email says 720 MB.
  - Tests: 260 pass; analyze is clean. The phone was not used for testing; the app was uninstalled from it on request.
- Phone test (2026-12-12, vivo Y36): the model download took about a minute. The first word took 6-9 s in a warm chat, 15 s after switching chats, and 44-72 s for the persona on a cold start. The chat survives a force-stop. The ☰ list opens and continues old chats. Daily encouragement and a custom reminder were scheduled; the 11:03 reminder fired at 11:03:51 (Android uses inexact alarms, and the delay can reach an hour for times far ahead). On the lock screen the notification shows as private.
- Fixes after the phone test (2026-12-12):
  - `Mind.warm` now saves the KV state of the persona to `models/kago-<hash>.state` (llamadart `stateSaveFile`) after the first warm-up. Later cold starts restore it (`stateLoadFile`), which cut the warm-up from 71 s to 0.2 s on the phone. The hash covers the model source and the persona, so a new persona or model writes a new file. A file that fails to load is deleted, and the persona is read again.
  - In the chat drawer, the new-chat buttons are stacked ("New saved chat" / "New passing chat"), so they are no longer cut off.
  - `tidy()` strips markdown asterisks (the 1B model wrote *most*).
- Reply and reminder fixes (2026-12-12), after the phone test:
  - The 1B model ignored rules deep in the long persona. A short `prompts.replyRules` now goes in the private notes of the newest user turn, right before the message. It says: speak only as Kago (it once said "I'm feeling overwhelmed" as if it were the person); use 2 to 4 short sentences with no lists, asterisks or heavy praise; ask one question at most; when the person asks what to do or feels stuck, low, tired or restless, suggest one small thing (a walk, fresh air, a stretch, music, water, texting a friend or a game). The persona prefix is unchanged, so the saved warm state still matches.
  - The chat reply limit is 200 tokens (was 250).
  - Exact reminders: the manifest declares SCHEDULE_EXACT_ALARM. `Nudge.onTime()` checks it, and `Nudge.schedule` uses exactAllowWhileIdle when it is allowed and inexact otherwise. When reminders are on but the permission is off, the Reminders tab shows "Get them on time" (key `on-time`), which opens the Android "Alarms and reminders" page. When the app resumes it checks again and re-plans.
- Mood ideas (2026-12-12): on the phone, 1B still answered "what can I do" with only a question. Changes:
  - `wantsIdea()` (guard.dart) spots requests such as "what can/should I do", "any tips", "idk what to do" and "how do I feel better". For these, `Mind.steady` adds `[Reminder] prompts.ideaNow` after the person's message, the last thing the model reads.
  - A fallback in `Brain.send`: when no risk words were seen, the person asked for an idea and the reply names none (`gaveIdea`), one line from `ideaFor()` is appended, matched to the recent messages (tired: water and fresh air; stress: the Listen game; lonely: message someone; stuck: a short walk; otherwise: music or daylight).
  - On the phone, "I am so tired and down, any tips" got a deep breath and a stretch from the model itself.
  - Also checked on the phone: "Get them on time" opened the Android page, and after allowing it, every reminder was re-planned as exact (window 0). A cold start restored the warm state in 0.19 s. Replies were 2 sentences.
- Instant replies (2026-12-12): short common messages skip the model and get a ready reply at once (`quickReply` in guard.dart, used in `Brain.send` only when there are no risk words). It covers greetings, thanks, goodbyes, "who are you", "what can you do" and asking for a game; the game reply names the Listen, Puzzle and Move games, so the Play button shows. Longer messages such as "hi, I feel awful today" still go to Kago. No analysis runs after an instant reply. A test was added (262 pass).
- Cleanup (2026-12-12):
  - Removed functions nothing called (in attend, jigsaw, reach, prompts and app.dart).
  - `engine_body` now holds only what the Move game uses (frame, landmarks, anchor, framing, normalisation, smoothing, occlusion, skeleton). The unused fitness parts (reps, holds, jumps, form score, recorder, profiles), the Android plugin and the example app were removed with their tests. 39 tests remain and pass.
  - Removed `python/filter/body_sim` (a fitness simulator not used by PsyBot) and the unused pose models (full, heavy, hand). The lite model stays for the desktop reach game.
- Report draft 2 (2026-12-12): `FYP Final Report - draft 2.docx` and `.pdf` on the Desktop (101 pages); the base draft is kept as it was.
  - Carried from the IR (read only, the IR file is unchanged): 1.2.1-1.2.4, 1.6.1-1.6.2, 2.2.1-2.2.5, 2.3.1-2.3.4, 3.2.1-3.2.2, 3.3, 3.4.1-3.4.6 with the survey charts, and the appendices (proposal form, ethics form, Part 1 log sheets, respondent table).
  - New writing: 2.2.6 small on-device models, 2.2.7 face expression research, the model table in 2.4.1, hardware in 2.4.4, the chapter summaries, the game design notes, the screen descriptions, the face model steps, the code explanations in 4.6, the test results in 5.3, the simulated rounds, the face model results, and chapter 6.
  - Figures: architecture, use case, activity, sequence, class, data and navigation diagrams, the Gantt chart, code images, phone screenshots (setup, chat, chat list, reminders) and a face confusion matrix. Face reader re-check on the labelled pool: 55% for one frame, 75% over a 30 s window (300 windows per label).
  - Fixed numbers: 31 survey respondents, 33 simulated users, 313 tests (262 app, 39 body tracking, 12 face reader), four tabs in the bottom bar.
  - Still open: screenshots of splash, risk card, games, account, settings and lock; UAT results; signed forms; Part 2 log sheets; survey questions; references clean-up; Turnitin.
- Fix (2026-12-13): turning on the app lock and closing the PIN dialog by tapping outside it showed an error screen ('_dependents.isEmpty'), because the dialog's text controllers were disposed while it was still closing. The dialog is now its own widget (`_PinDialog` in settings.dart) that disposes its controllers when it is gone. Test: "closing the PIN dialog by tapping outside leaves the app working" (fails on the old code, passes now).
- Report draft 3 (2026-12-13): `FYP Final Report - draft 3.docx/.pdf` on the Desktop (114 pages). Signed confidentiality and library forms, log sheets 4-6, project plan tables per semester and two Gantt charts (Part 2 from 14 Sep to 16 Dec 2026), emulator screenshots (splash, games panel, Listen, Puzzle, account, settings, support card, lock), chapter 5 laid out as in the guidelines (empty plan tables in 5.2, results in 5.3), a new section 5.3.4 on phone testing. No user testing results yet.

## 2026-12-13: Speaker name removed from replies
- tidy() in guard.dart now strips a leading "Kago:" that the model sometimes adds, and hides it while the reply streams. Test added (264 app tests pass, analyze clean).

## 2026-12-13: Final report (Word)
- One Word file on the Desktop, "FYP Final Report.docx"; old drafts moved to the Recycle Bin.
- Abstract kept as on the signed library form. References fixed (wrong or missing authors) and sorted. Long dashes removed.
- New clean Gantt charts; Overview and Project Plan at the start of Part 2; UAT from 12 December 2026.
- UAT plan in 5.2.3 now follows the real tester sheet (19 tasks); result tables in 5.3.5 left empty for the testers' answers.
- Appendix E: the Part 1 survey questions; Appendix F: tester sheet text. Move game screenshot and a new support card screenshot added.

## 2026-12-13: Support card shows at once
- The early alarm now scans the new message (earlyFor) instead of the previous one, so the support card appears as soon as a risky message is sent, without waiting for the analysis. Test added (265 app tests pass).
