# Dzyn

![Dzyn writing a dictation under the notch](docs/demo.gif)

Streaming dictation for the Mac that never leaves it. Press the microphone key, talk, and your words appear under the
notch as you speak; finished sentences are typed into whatever field you are in. English, Ukrainian and Russian.

Dzyn runs [tinyasr](https://github.com/dkaraush/tinyasr), a small streaming speech recognizer, entirely on your Mac.
There is no account, no server and no subscription.

## Features

- **Live text under the notch.** Words appear while you talk: final ones bright, ones that may still change pale.
  A shade pours out of the notch and blurs the screen behind the text.
- **Typed where you are.** Each finished sentence goes into the focused field as you speak. If you switch apps or
  click away, the rest goes to the clipboard instead, and Dzyn tells you.
- **One key.** Click the microphone key (F5) to start and again to finish, or hold it while you talk. Esc cancels.
  Fn, right Option or right Command work too.
- **Private.** Audio is processed in memory and never stored. The history keeps text and time only, on this Mac,
  for 30 days by default; you can shorten it, keep it forever, turn it off or clear it. Dictations made in password
  fields are never saved.
- **Small.** The app with its speech model is about 40 MB.

## Requirements

- A Mac with Apple Silicon and macOS 15 or later. The window follows the macOS 26 design on macOS 26 and later.
- Microphone and Accessibility permissions: the first to hear you, the second to see the dictation key and type text.

## Build

You need Xcode (Swift 6 tools) and Rust ([rustup](https://rustup.rs)).

```bash
git clone <this repository> && cd Dzyn
./scripts/setup_tinyasr.sh   # fetches tinyasr at a pinned commit, patches and builds it, unpacks the models
swift test
./scripts/make_app.sh        # builds and signs dist/Dzyn.app
open dist/Dzyn.app
```

`make_app.sh` signs with your Apple Development certificate if you have one. Without it the app is signed ad hoc,
and macOS asks for the permissions again after every rebuild.

The engine tests synthesize their speech with the system voices Milena and Samantha
(System Settings › Accessibility › Spoken Content › System Voice › Manage Voices).

## How it works

```
Sources/
  DzynCore/        everything that can be tested without a screen
    Engine         Swift wrapper over the tinyasr C API
    MicCapture     16 kHz mono audio from the default input
    HotkeyMonitor  the dictation key, through a Quartz event tap
    KeyRemapper    gives the microphone key to Dzyn while it runs (hidutil), and back
    GestureMachine click, hold, double press and cancel
    DictationController  microphone → engine → text, and where the text may go
    TextSink       types text into the focused field, or copies it
    History        past dictations on disk
    NotchShade, WaveField, TextFlow   the geometry of the overlay
  Dzyn/            the app
    App/           entry point and lifecycle
    Dictation/     wires DzynCore together
    Overlay/       the text, shade and ripple under the notch
    Window/        the main window
    Features/      Home (with a Metal demo), History, Settings
  CTinyASR/        module map for the tinyasr header
  dzyn-probe/      a command-line tool for measuring the engine
```

The overlay blurs and bends whatever is on screen without capturing it: the window server does the work, through
private Core Animation classes (`CABackdropLayer` with the `variableBlur` and `displacementMap` filters). Where they
are missing, a system material stands in for the blur and the ripple is left out.

While Dzyn runs, the microphone key is remapped to F18 so that it no longer opens system Dictation. Quitting Dzyn
restores it. If Dzyn crashes, the key stays remapped until Dzyn runs and quits again, or until the Mac restarts.

## Contributing

Issues and pull requests are welcome. Work happens on `develop`; please branch from it (`feature/…`, `fix/…`) and
keep commit messages to one line in the conventional style (`feat: …`, `fix: …`, `chore: …`). Run `swift test`
before you open a pull request.

## Author

Made by Danyil Kobzar — [GitHub @polodarb](https://github.com/polodarb), [X @polodarb](https://x.com/polodarb).

## License

GPL-3.0-or-later, see [LICENSE](LICENSE). tinyasr, its models, Silero VAD and the YODAS v3 training data are
credited in [NOTICE.md](NOTICE.md).
