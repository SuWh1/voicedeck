<p align="center">
  <img src="Resources/AppIcon.png" width="128" alt="Voicedeck app icon">
</p>

<h1 align="center">Voicedeck</h1>

<p align="center">
  <b>Free, open-source voice typing for Mac.</b><br>
  Hold a key, talk, let go. Your words appear where your cursor is.
</p>

<p align="center">
  <a href="https://github.com/SuWh1/voicedeck/actions/workflows/ci.yml"><img src="https://github.com/SuWh1/voicedeck/actions/workflows/ci.yml/badge.svg" alt="Test status"></a>
  <img src="https://img.shields.io/badge/macOS-26%2B-black" alt="macOS 26 or later">
  <img src="https://img.shields.io/badge/Apple%20silicon-required-black" alt="Apple silicon required">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT license"></a>
</p>

<p align="center">
  <img src="docs/demo.gif" width="760" alt="Animation: hold Right Command, talk while the bars move, let go, and the sentence appears in a message">
</p>

Voicedeck runs OpenAI's [Whisper](https://github.com/openai/whisper) speech model on your Mac and types what you say into any app. It works offline, needs no account and costs nothing. It is a free alternative to Wispr Flow and Superwhisper.

[Install](#install) · [Set up](#set-up) · [How to use it](#how-to-use-it) · [Privacy](#privacy) · [Build from source](#build-from-source)

## What you get

- Voice typing in any app where you can paste text.
- A short English sentence in about half a second on an M5.
- Around 100 languages. Pick the ones you speak and Voicedeck works out which one you are using.
- A small pill at the bottom of the screen that shows when it is listening or writing.
- A hands-free mode for long dictation.
- Your own word list, so "cloud code" always becomes "Claude Code".
- A speech detector that keeps silence and background noise from turning into made-up words.
- Your clipboard back after every paste.

<p align="center">
  <img src="docs/pill.png" width="600" alt="The pill in three states: idle, listening with moving bars, and writing with a spinner">
</p>

## Install

You need a Mac with Apple silicon, macOS 26 or later, and about 600 MB of free space.

1. Download **Voicedeck.zip** from the [latest release](https://github.com/SuWh1/voicedeck/releases/latest).
2. Open the zip and drag **Voicedeck.app** to your **Applications** folder.
3. Open Voicedeck. Apple has not checked this app, so macOS shows a warning the first time. Click **Done**, open **System Settings › Privacy & Security**, scroll down and click **Open Anyway**.

You can also skip the warning with one command in Terminal:

```sh
xattr -dr com.apple.quarantine /Applications/Voicedeck.app
```

## Set up

Settings opens by itself the first time. Finish the three steps at the top. Each one gets a green check.

<p align="center">
  <img src="docs/settings.png" width="420" alt="Voicedeck Settings with the three setup steps: speech model, microphone and accessibility">
</p>

1. **Speech model.** Click **Download** and wait for 574 MB. You only do this once.
2. **Microphone.** Click **Allow…**.
3. **Accessibility.** Click **Open Settings…** and turn on **Voicedeck** in the list. Voicedeck needs this to notice the talk key and to paste.

> [!TIP]
> Can't find the Accessibility list? Open **System Settings › Privacy & Security**. On macOS 27 the page is called **Device Control and Data Access**. On macOS 26 it is called **Accessibility**. The other Accessibility page, in the main sidebar, is for vision and hearing settings.

### Where the model comes from

The model is `ggml-large-v3-turbo-q5_0.bin` from the [whisper.cpp page on Hugging Face](https://huggingface.co/ggerganov/whisper.cpp). Voicedeck checks the file against a known checksum every time it starts.

<details>
<summary>Download the model by hand</summary>

Quit Voicedeck and run:

```sh
mkdir -p ~/Library/Application\ Support/Voicedeck
cd ~/Library/Application\ Support/Voicedeck
curl -LO https://huggingface.co/ggerganov/whisper.cpp/resolve/5359861c739e955e79d9a303bcbc70fb988958b1/ggml-large-v3-turbo-q5_0.bin
shasum -a 256 ggml-large-v3-turbo-q5_0.bin
```

The last line should start with `394221709cd5ad1f40c46e6031ca61bce88931e6e088c188294c6d5a55ffa7e2`.

</details>

## How to use it

Click where you want to type, then:

| Do this | What happens |
|---|---|
| Hold **Right ⌘**, talk, let go | Your words are pasted |
| Double-tap **Right ⌘**, or click the pill | Hands-free: let go of the key and keep talking |
| Press **Right ⌘** again, or click ■ | Finish hands-free |
| Press **Esc**, or click ✕ | Throw the recording away |
| Menu bar icon › **Copy Last Dictation** | Get your text back if the paste went nowhere |

You can change the talk key to Right ⌥ or the Globe key. For the Globe key, first set **System Settings › Keyboard › Press 🌐 key to** to **Do Nothing**.

### Teach it your words

When Voicedeck keeps getting a name wrong, add it under **Settings › Your words**. Put what it writes on the left and what you want on the right.

<p align="center">
  <img src="docs/words.png" width="420" alt="Voicedeck Settings with two languages and two word fixes">
</p>

## Privacy

- Your Mac does all the speech recognition. Recordings stay in memory and are never saved to disk.
- Voicedeck goes online only to download the model.
- Your last dictation stays in memory until you quit. There is no history.
- While it pastes, your text is on the clipboard for less than a second. It is marked so clipboard managers can skip it, and it does not sync to your other Apple devices.
- If a password from a password manager was on the clipboard, Voicedeck does not put it back.

## Known limits

- Mixing two languages in one sentence gives more mistakes.
- English is the fastest. Other languages, and recordings over 14 seconds, take longer.
- Voicedeck uses about 750 MB of memory while it is open, because the model stays loaded.
- After an update, macOS may forget the Accessibility permission. Remove Voicedeck from the list with **−** and add it again.

## Build from source

You need Xcode 26 or later.

```sh
git clone https://github.com/SuWh1/voicedeck.git
cd voicedeck
make install
```

`make test` runs the unit tests. `make e2e` drives the real app, so your terminal needs Accessibility access and the model must be downloaded first.

You can also transcribe audio files:

```sh
/Applications/Voicedeck.app/Contents/MacOS/Voicedeck --transcribe recording.wav
```

Issues and pull requests are welcome.

## Uninstall

Quit Voicedeck from its menu bar icon, then run:

```sh
rm -rf /Applications/Voicedeck.app ~/Library/Application\ Support/Voicedeck
defaults delete dev.voicedeck.Voicedeck
```

## License

Voicedeck is under the [MIT License](LICENSE). It uses [whisper.cpp](https://github.com/ggml-org/whisper.cpp), OpenAI's Whisper model and [Silero VAD](https://github.com/snakers4/silero-vad), all MIT ([details](THIRD-PARTY-LICENSES.md)). Voicedeck is not affiliated with Wispr or OpenAI.
