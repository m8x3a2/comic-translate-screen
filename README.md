# Comic Translate Screen

[Русская версия](README.ru.md)

**Translate comics, manga, manhwa, webtoons — and anything on your phone's screen.** The program finds the
text, reads it, translates it, removes the original from the bubbles and letters the translation in. It runs
on Windows and Android, by default entirely on your own device: no accounts, no subscriptions, no telemetry.

![A translated page, the original and the translation on the right](docs/images/windows-main.png)

## What it does

### Translation through your own AI chat — its strongest side

Want ChatGPT-, Claude- or DeepSeek-level translation without API keys or paying per token? The program
prepares everything for your chat: pictures of the bubbles labelled `[01-003]` and the instructions. You send
them to the chat, paste the answer back, and the translation goes into the bubbles by itself.

- **On a computer** — "Copy for the chat": the instructions and the pictures go to the clipboard together;
  one **Ctrl+V** in the chat's field attaches everything.
- **On a phone** — "Send to the chat": the share list, pick the chat app, and the instructions and the
  pictures go in one action. On a phone the exchange window fills the screen.
- **ZIP** — everything in one file, when the chat prefers an archive.
- Before sending you see what is prepared: "2 pages · 34 lines · 2 pictures".
- The answer is checked: which lines are missing and which translation does not fit its bubble; the missing
  ones can be asked for in a second message.
- A long chapter can go in parts; the glossary of names and translation styles (lively dialogue, no
  officialese…) go into the instructions by themselves.
- The program **sends nothing itself**: you open the chat, in your own browser or app.

![The chat exchange window](docs/images/windows-exchange.png)

### The Screen Translator (Android)

A ball over any game, site or reader: tap it and the translation lies right over the text on the screen.
Draw a frame by hand or translate the whole screen.

### Offline, without internet

- Finding text, reading and cleaning are neural networks on your device (ONNX Runtime).
- Offline translation English ↔ Russian (OPUS-MT). Higher levels are Index-Translate networks through
  llama.cpp (on a computer and on an arm64 phone): livelier, following the glossary, from other languages too.
- An offline English → Russian dictionary (Wiktionary), slang and examples included.
- Models download in the program (with percent and fallback addresses), or by hand from their links and then
  imported from disk.

![The links of a model to download it by hand](docs/images/windows-models.png)

### The look of the original

- The translation takes the letter case, bold, italic and outline of the source lettering; long words break
  by syllables.
- 16 free fonts with Cyrillic, and "Suggest a font" names the ones closest to the page's lettering.
- A look of its own for any word; named styles change every bubble at once.
- Everything can be fixed by hand: frames, mask brush and eraser, moving, turning, text size.

### Comfort

- `.ctsproj` projects with autosave and crash recovery.
- Export to a folder, ZIP, CBZ, CB7, PDF and **PSD with editable text layers** for Photoshop.
- Webtoon mode: all pages as one strip; a bubble on the seam between pages is translated whole.
- **Settings templates**: set it up "for manga", "for a game", save, and switch from the menu in one click;
  templates move to another device with the settings.
- For weak devices: "Unload models before the next step" keeps one network in memory at a time.
- 40 source languages: English, Japanese, Chinese, Korean, Russian and more.

## Download

Builds are published in [Releases](https://github.com/m8x3a2/comic-translate-screen/releases): a `.zip` for Windows and an
`.apk` for Android. The program offers to download the models on first start (or in Settings → Models).

If Windows says "Bad Image" about some `.dll` on start (error 0xc0e90002), Smart App Control or SmartScreen does not
trust the files of a downloaded archive (the build is not signed yet). Before unpacking, open the `.zip`'s properties,
tick "Unblock", and unpack again. It usually passes by itself too once Windows has checked the file.

## Getting started

1. Open pictures, a folder, a comic archive (CBZ, ZIP, EPUB, CBR, CB7), PDF or PSD — with the button or by
   dropping them on the window.
2. At the top, pick the source and target languages.
3. Press **"Translate all"** (Ctrl+Enter) — or **"Chat"** to translate through your own AI chat.
4. Fix what you like and press **"Export"**.

Hints are in the program itself: the "i" by settings, "?" in windows, **F1** for keyboard shortcuts.

## Principles

- **Local by default.** Anything that sends data over the network is marked and asks first.
- **No accounts, no credits, no telemetry.**
- **API keys** live in the operating system's secure storage and never reach logs or bug reports.
- **Pluggable.** Reading, translation, text detection and cleaning share common interfaces
  ([docs/PLUGINS.md](docs/PLUGINS.md)).

## Plans

- **In-app documentation** — at the very end, once the builds are stable: how to do things, which models and
  translators to choose, how each feature works and what it is for; exportable, to load into an AI and ask
  about the program.
- Chat exchange: comparing the answers of two chats line by line; "Continue in a new chat" — a short summary
  (names, forms of address, what happened in the last scenes) for a fresh conversation.
- Better automatic detection of the source language.

More in [docs/ROADMAP.ru.md](docs/ROADMAP.ru.md) (Russian); the history of the port in
[docs/MILESTONES.md](docs/MILESTONES.md).

## If something breaks

Settings → General → "Build a bug report", and send the zip with what you were doing. Keys and the path to
your user folder are masked in it. More in [docs/DIAGNOSTICS.md](docs/DIAGNOSTICS.md).

## Building from source (Windows)

Requirements: Flutter 3.47+ (Dart 3.13+), Visual Studio 2022 Build Tools with "Desktop development with C++"
and the "C++ ATL" component, Windows Developer Mode on.

```bash
flutter pub get
cd apps/comic_translate
flutter build windows
```

For an Android APK with the commit shown in About, run `./tools/build_android.ps1` from the repository root in PowerShell.

This gives `comic_translate.exe` (the application) and `cts.exe` (the command line, [docs/CLI.md](docs/CLI.md)).
See also [Architecture](docs/ARCHITECTURE.md) and [Contributing](CONTRIBUTING.md).

## Origin and license

Comic Translate Screen is an independent project, a Dart/Flutter rewrite based on
[ogkalu2/comic-translate](https://github.com/ogkalu2/comic-translate) (Apache-2.0). It is **not** an official
version of Comic Translate and is not affiliated with its authors. Author: [m8x3a2](https://github.com/m8x3a2).

[Apache License 2.0](LICENSE). See [NOTICE](NOTICE) for attribution. If you use this project — change it,
build your own on top of it, or take parts of it — keep the [NOTICE](NOTICE) file (the license requires it)
and please credit the author, **m8x3a2**, with a link to https://github.com/m8x3a2/comic-translate-screen.

The pages in the screenshots are from [Pepper&Carrot](https://www.peppercarrot.com) by David Revoy, CC BY 4.0.
