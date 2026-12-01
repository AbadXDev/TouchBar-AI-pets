<p align="center">
  🌐 <a href="README.md">Español</a> · <strong>English</strong>
</p>

<p align="center">
  <img src="assets/icon.png" width="160" alt="TouchBar AI Pets">
</p>

<h1 align="center">TouchBar AI Pets ✨</h1>

<p align="center"><strong>By AbadXDev</strong></p>

Pixel-art AI pets living in your MacBook Pro's Touch Bar, showing what each AI is doing without opening the chat.

<p align="center">🌐 <strong>Bilingual:</strong> the interface automatically follows your Mac's language — English or Spanish. You can also choose it per app in System Settings → General → Language & Region.</p>

### Codex

![Codex ready](assets/codex-idle.png)
![Codex working](assets/codex-working.png)
![Codex needs you](assets/codex-waiting.png)
![Codex task finished](assets/codex-done.png)

### Claude

![Claude ready](assets/claude-idle.png)
![Claude working](assets/claude-working.png)
![Claude needs you](assets/claude-waiting.png)
![Claude task finished](assets/claude-done.png)

### Grok Build

![Grok Build ready](assets/cursor-idle.png)
![Grok Build working](assets/cursor-working.png)
![Grok Build needs you](assets/cursor-waiting.png)
![Grok Build task finished](assets/cursor-done.png)

### Muse

![Muse ready](assets/muse-idle.png)
![Muse working](assets/muse-working.png)
![Muse needs you](assets/muse-waiting.png)
![Muse task finished](assets/muse-done.png)

## The pets

| Pet | AI | How it's detected |
|---|---|---|
| 🧁 **Muse** (cream with a spark) | Muse (Meta AI) | Real state from `state.json` (see below) |
| ✳️ **Claude** (clay with an asterisk) | Claude / Claude Code (Anthropic) | App open and, with the Claude Code integration included in this repo, real Claude Code state |
| 🌀 **Codex** (green with a swirl) | ChatGPT / Codex (OpenAI) | App open and in front |
| 🧊 **Grok Build** (gray cube) | Grok Build (formerly Cursor) | App open and in front |

In **Automatic** mode, the Touch Bar shows the pet of the AI in use: the AI you're using wins when it's working, waiting, or just finished; otherwise, the AI you have in front appears. You can also pin a pet from the menu bar menu.

## States

- **Ready** — waiting
- **Working…** — on a task (with a timer for Muse)
- **Needs you** — waiting for your reply or a permission
- **Done!** — finished (with confetti 🎉)

Tapping the pet in the Touch Bar brings that AI's app to the front. And if you **press and hold** it, it shows more details about that AI: for Muse, the current task and elapsed time; for Claude, the model, context used and limits (with the Claude Code integration included in this repo) or its active sessions; for Codex and Grok Build, whether the app is in front or in the background. It returns on its own after 8 seconds.

## Download and install (recommended)

Download the installer from [Releases](https://github.com/AbadXDev/TouchBar-AI-pets/releases/latest) (`TouchBar-AI-Pets-<version>.pkg`), open it and follow the steps: it installs the app in Applications, sets up auto-start and opens it. If your Mac has no Touch Bar, the installer tells you and installs nothing.

> The installer is not notarized by Apple, so macOS may block it the first time: right-click the `.pkg` → **Open**, or go to System Settings → Privacy & Security → **Open Anyway**.

## Install from source

```bash
./install.sh          # builds, sets up auto-start and opens it
./install.sh --uninstall
./build-pkg.sh        # builds the .pkg installer
```

Requires a MacBook Pro with a Touch Bar (see the compatible list below) and the Xcode command line tools (`swiftc`). If your Mac has no Touch Bar, the installer tells you and installs nothing: without a Touch Bar, this app is no fun.

## Compatible Macs (every Mac with a Touch Bar)

The Touch Bar only ever existed on these MacBook Pro models (no MacBook Air ever had one):

| Model | Years | Chip |
|---|---|---|
| MacBook Pro 13" (4 Thunderbolt 3 ports) | 2016–2020 | Intel |
| MacBook Pro 13" (2 Thunderbolt 3 ports) | 2019–2020 | Intel |
| MacBook Pro 15" | 2016–2019 | Intel |
| MacBook Pro 16" | 2019 | Intel |
| MacBook Pro 13" | 2020 | Apple M1 |
| MacBook Pro 13" | 2022 | Apple M2 |

Note: the 13" MacBook Pro with 2 ports from 2016 and 2017 does **not** have a Touch Bar (it has function keys), and no model from 2021 onward has one, except the 13" M2 from 2022, which was the last. The app is universal (Intel + Apple Silicon) and requires macOS 11 or later, so it runs on every model in the table.

## Claude Code integration (real details)

The Claude pet shows the real state of **Claude Code** (model, context used, tokens written and usage limits) if you install the integration included in `claude-code/`:

```bash
python3 claude-code/install-claude-code-integration.py            # installs statusline + hooks
python3 claude-code/install-claude-code-integration.py --uninstall
```

It merges into `~/.claude/settings.json` (with a backup) a statusline that saves data to `~/.claude/claudebar/status.json` and hooks that log each session to `~/.claude/claudebar/sessions/`. The app reads those files: in Automatic mode, Claude Code wins when it's working or waiting for permission, and pressing and holding its pet shows the model, context and limits. Requires Claude Code installed (`curl -fsSL https://claude.ai/install.sh | bash`) and signed in with your account.

## Muse state

The Muse pet reads `~/Library/Application Support/TouchBarMuse/state.json`:

```json
{"state":"working","task":"Compiling the project","since":1795933706}
```

`state` can be `idle`, `working`, `waiting` or `done`. The `musebar.sh` script writes it for you:

```bash
./musebar.sh working "Compiling the project"
./musebar.sh done "Project compiled"
```

---

## Credits

Inspired by [touchbar-claude](https://github.com/nokzon/touchbar-claude) by **nokzon** (this repo is a fork). The TouchBar AI Pets implementation —multiple pets, automatic detection, icon and Spanish/English texts— is by **AbadXDev**.

MIT License.
