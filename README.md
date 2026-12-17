<p align="center">
  <img src="docs/images/banner-dark.png#gh-dark-mode-only" alt="hyperbox. Hyper fast email client for the modern human, written in Rust. Free and open source. For Linux, macOS and Windows. Under it, the Hyperbox window: the sidebar with three accounts, the Unified Inbox and an open thread." width="880">
<img src="docs/images/banner-light.png#gh-light-mode-only" alt="hyperbox. Hyper fast email client for the modern human, written in Rust. Free and open source. For Linux, macOS and Windows. Under it, the Hyperbox window: the sidebar with three accounts, the Unified Inbox and an open thread." width="880">
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0--or--later-5a49f0?style=flat-square" alt="License: GPL-3.0-or-later"></a>
  <img src="https://img.shields.io/badge/platform-Linux%20%C2%B7%20macOS%20%C2%B7%20Windows-5a49f0?style=flat-square" alt="Platform: Linux, macOS and Windows">
  <img src="https://img.shields.io/badge/Rust-2024-5a49f0?style=flat-square&logo=rust&logoColor=white" alt="Rust 2024 edition">
  <img src="https://img.shields.io/badge/Qt-6%20%C2%B7%20QML-5a49f0?style=flat-square&logo=qt&logoColor=white" alt="Qt 6 and QML">
  <a href="https://discord.gg/SWndJDP7tn"><img src="https://img.shields.io/badge/Discord-community-5a49f0?style=flat-square&logo=discord&logoColor=white" alt="Discord: the Hyperbox community"></a>
  <a href="https://paypal.me/hossamsaraya"><img src="https://img.shields.io/badge/Donate-PayPal-5a49f0?style=flat-square&logo=paypal&logoColor=white" alt="Donate to Hyperbox with PayPal"></a>
</p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="#features">Features</a> ·
  <a href="#screenshots">Screenshots</a> ·
  <a href="#how-hyperbox-compares">Compare</a> ·
  <a href="#documentation">Docs</a> ·
  <a href="#support-hyperbox">Donate</a> ·
  <a href="https://discord.gg/SWndJDP7tn">Discord</a>
</p>

<br>

<img src="docs/images/dark-film.webp#gh-dark-mode-only" alt="The first start of Hyperbox: Add your first account, the address, the provider found, the app password, the checks, Getting your mail, and the Unified Inbox with three accounts.">
<img src="docs/images/light-film.webp#gh-light-mode-only" alt="The first start of Hyperbox: Add your first account, the address, the provider found, the app password, the checks, Getting your mail, and the Unified Inbox with three accounts.">

<p align="center">Every account in one calm window. A calendar and booking links beside your mail.<br>Your mail stays on your computer.</p>

<table align="center">
  <tr>
    <td align="center" width="240"><a href="docs/bench/README.md"><b>17 ms</b></a><br><sub>from a click to an open mail</sub></td>
    <td align="center" width="240"><a href="docs/adr/0022-mail-pages-drawn-by-the-app.md"><b>No browser inside</b></a><br><sub>HTML mail drawn on the GPU</sub></td>
    <td align="center" width="240"><b>Offline</b><br><sub>read, write and search on a train</sub></td>
  </tr>
</table>

## Install

```sh
curl -fsSL https://hyperbox.email/install.sh | sh
```

<sub>Linux x86_64 and aarch64 (beta) · macOS on Apple silicon and Intel · the app updates itself · `sh -s -- --uninstall` removes it · Windows: below</sub>

<details>
<summary><b>Arch Linux</b></summary>
<br>

```sh
yay -S hyperbox-bin
```

pacman updates it.

</details>

<details>
<summary><b>Nix</b> · NixOS and Nix on Linux</summary>
<br>

```sh
nix profile install github:daedlock/hyperbox
```

The flake builds Hyperbox from source with the Qt of nixpkgs. `nix profile upgrade hyperbox` updates it. In a NixOS configuration, add the flake as an input and `inputs.hyperbox.packages.${pkgs.system}.default` to `environment.systemPackages`.

</details>

<details>
<summary><b>AppImage</b> · Ubuntu, Debian, Fedora and others</summary>
<br>

1. Download the AppImage from the [releases page](https://github.com/daedlock/hyperbox/releases) (`linux-aarch64` on an ARM machine: beta, Ubuntu 24.04 or later).
2. Make it executable and start it once:

   ```sh
   mkdir -p ~/Applications && mv ~/Downloads/Hyperbox-*-linux-x86_64.AppImage ~/Applications/Hyperbox.AppImage
   chmod +x ~/Applications/Hyperbox.AppImage && ~/Applications/Hyperbox.AppImage
   ```

3. Hyperbox is now in your launcher.

No start? Install `fuse3`. On a tiling window manager, start a [keyring](docs/install.md#keyring-linux) first.

</details>

<details>
<summary><b>macOS</b> · Homebrew or DMG</summary>
<br>

With [Homebrew](https://brew.sh):

```sh
brew install --cask daedlock/tap/hyperbox
```

Or by hand:

1. Download the DMG for your Mac from the [releases page](https://github.com/daedlock/hyperbox/releases): `macos-arm64` for Apple silicon (M1 and later), `macos-x86_64` for an Intel Mac.
2. Drag Hyperbox to Applications.
3. At the first open, macOS cannot verify Hyperbox (it is signed, not notarized). Click **Done**, then **System Settings › Privacy & Security › Open Anyway**. This happens once.

</details>

<details>
<summary><b>Windows</b> · installer or Scoop</summary>
<br>

In PowerShell:

```powershell
irm https://hyperbox.email/install.ps1 | iex
```

It takes the installer for your PC (x64, or ARM64: beta), checks it against `SHA256SUMS` and installs Hyperbox for your user. With [Scoop](https://scoop.sh):

```powershell
scoop bucket add hyperbox https://github.com/daedlock/scoop-bucket
scoop install hyperbox/hyperbox
```

Or by hand:

1. Download `Hyperbox-<version>-windows-x86_64-Setup.exe` from the [releases page](https://github.com/daedlock/hyperbox/releases) (`windows-arm64` for an ARM PC, such as a Snapdragon laptop: beta, not yet tested on an ARM device).
2. Open it. It installs Hyperbox for your user only (no administrator) and adds it to the Start menu and the desktop.
3. Windows can say "Windows protected your PC": Hyperbox does not have a code signing certificate from a known publisher yet. Click **More info**, then **Run anyway**. This happens once.

No install: download `Hyperbox-<version>-windows-x86_64-Portable.zip` (or `windows-arm64`), unzip it and start `Hyperbox.exe`.

Windows 10 (version 1903) or later, x64; Windows 11 on ARM64 (beta).

</details>

<details>
<summary><b>Build from source</b></summary>
<br>

Rust 1.89 or later, Qt 6 (Quick, Multimedia), clang and [sccache](https://github.com/mozilla/sccache). On Arch Linux:

```sh
sudo pacman -S --needed base-devel git clang rustup sqlite \
    qt6-base qt6-declarative qt6-shadertools qt6-svg qt6-multimedia
rustup default stable && cargo install sccache --locked
git clone https://github.com/daedlock/hyperbox.git && cd hyperbox
cargo run --release -- --demo     # demo accounts first
```

More: [launcher install](docs/install.md#install-a-source-build-for-your-user) · [dev setup](CONTRIBUTING.md)

</details>

<sub>Every step and every system: [install guide](docs/install.md).</sub>

## Features

<table>
  <tr>
    <td width="50%" valign="top"><b>One inbox for every account</b><br>Gmail, Outlook, Fastmail, iCloud, Proton and any IMAP server, each with its own color.</td>
    <td width="50%" valign="top"><b>Local-first</b><br>Every action changes your computer first and the server after. Press <kbd>Z</kbd> to undo.</td>
  </tr>
  <tr>
    <td valign="top"><b>Search as you type</b><br>Full-text search over all your mail, on your computer, with each key.</td>
    <td valign="top"><b>Calendar and booking links</b><br>Google, Microsoft 365 and CalDAV calendars, and one link where people book your free time.</td>
  </tr>
  <tr>
    <td valign="top"><b>AI agents, on your terms</b><br>A built-in MCP server for Claude Code, Codex and Cursor, with access per account and Undo. <a href="docs/guide.md#ai-agents">Connect an agent</a></td>
    <td valign="top"><b>Private by design</b><br>No scripts in mail, remote images blocked until you allow them, tokens in the system keyring.</td>
  </tr>
  <tr>
    <td valign="top"><b>At home on your desktop</b><br>Your desktop's accent color, light and dark mode, 10 themes, native Wayland, a tray icon on Linux and Windows, a menu bar item on macOS.</td>
    <td valign="top"><b>Every action has a key</b><br><kbd>Ctrl</kbd>+<kbd>K</kbd> opens the command palette, and <kbd>?</kbd> shows every shortcut.</td>
  </tr>
</table>

## Screenshots

<table>
  <tr>
    <td width="50%">
      <img src="docs/images/dark-calendar.png#gh-dark-mode-only" alt="The calendar week view with events from three accounts.">
<img src="docs/images/light-calendar.png#gh-light-mode-only" alt="The calendar week view with events from three accounts.">
      <p align="center"><b>Calendar.</b> Every account's calendars in one week.</p>
    </td>
    <td width="50%">
      <img src="docs/images/dark-booking.png#gh-dark-mode-only" alt="Booking settings: the booking link, three event types and the hours.">
<img src="docs/images/light-booking.png#gh-light-mode-only" alt="Booking settings: the booking link, three event types and the hours.">
      <p align="center"><b>Booking.</b> Your link, your event types, your hours.</p>
    </td>
  </tr>
  <tr>
    <td width="50%">
      <img src="docs/images/dark-palette.png#gh-dark-mode-only" alt="The command palette over an open thread, with Reply, Archive and Move to folder.">
<img src="docs/images/light-palette.png#gh-light-mode-only" alt="The command palette over an open thread, with Reply, Archive and Move to folder.">
      <p align="center"><b>Command palette.</b> Every action, one key away.</p>
    </td>
    <td width="50%">
      <img src="docs/images/dark-settings.png#gh-dark-mode-only" alt="Appearance settings: mode, layout, motion and the themes.">
<img src="docs/images/light-settings.png#gh-light-mode-only" alt="Appearance settings: mode, layout, motion and the themes.">
      <p align="center"><b>Appearance.</b> Your desktop's colors or one of 10 themes, in three layouts.</p>
    </td>
  </tr>
</table>

## How Hyperbox compares

Hyperbox is the only one here with booking links, and its AI agents can work on your calendar and settings too, not only your mail. With Flectar Mail, it is one of two that show HTML mail without a browser engine: Hyperbox lays mail out with [litehtml](https://github.com/litehtml/litehtml) and draws it on the GPU.

<table>
  <thead>
    <tr><th></th><th colspan="2">Mail rendering</th><th colspan="2">AI</th><th colspan="2">Calendar</th><th colspan="1">Privacy</th><th colspan="2">Platforms and license</th></tr>
    <tr><th></th><th>No browser inside<br><sub>HTML mail without Chromium, WebKit or Gecko</sub></th><th>Native app<br><sub>not Electron or a web page</sub></th><th>AI agents (MCP)<br><sub>what an agent can do</sub></th><th>Built-in AI</th><th>Calendar</th><th>Booking links</th><th>Mail on your computer<br><sub>works offline</sub></th><th>Linux, macOS, Windows</th><th>Free and open source</th></tr>
  </thead>
  <tbody>
    <tr><td><b>Hyperbox</b></td><td align="center">✅ litehtml</td><td align="center">✅ Qt Quick</td><td align="center">✅ mail, calendar, settings, with Undo</td><td align="center">✅ signatures, with your Claude Code or Codex</td><td align="center">✅</td><td align="center">✅ ¹</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅ GPL</td></tr>
    <tr><td>Flectar Mail</td><td align="center">✅ Blitz</td><td align="center">✅ Slint</td><td align="center">✅ reads mail and events</td><td align="center">✅</td><td align="center">✅</td><td align="center">❌</td><td align="center">✅</td><td align="center">✅ and phones</td><td align="center">✅ AGPL</td></tr>
    <tr><td>Nimbra</td><td align="center">❌ system web view</td><td align="center">✅ GPUI</td><td align="center">✅ mail</td><td align="center">✅ ²</td><td align="center">❌</td><td align="center">❌</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅ MIT</td></tr>
    <tr><td>Penguin Mail</td><td align="center">❌ WebKitGTK, WebView2</td><td align="center">✅ GTK</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">❌</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅ GPL</td></tr>
    <tr><td>Mailspring</td><td align="center">❌ Chromium</td><td align="center">❌ Electron</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td><td align="center">❌</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅ GPL</td></tr>
    <tr><td>Godwit</td><td align="center">❌ system web view</td><td align="center">✅ ³</td><td align="center">✅</td><td align="center">✅</td><td align="center">❌</td><td align="center">❌</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅</td></tr>
    <tr><td>Thunderbird</td><td align="center">❌ Gecko</td><td align="center">❌</td><td align="center">❌</td><td align="center">❌</td><td align="center">✅</td><td align="center">paid web service</td><td align="center">✅</td><td align="center">✅</td><td align="center">✅ MPL</td></tr>
    <tr><td>KMail</td><td align="center">❌ Qt WebEngine</td><td align="center">✅ Qt Widgets</td><td align="center">❌</td><td align="center">✅ off by default</td><td align="center">in Kontact</td><td align="center">❌</td><td align="center">✅</td><td align="center">Linux</td><td align="center">✅</td></tr>
    <tr><td>Evolution</td><td align="center">❌ WebKitGTK</td><td align="center">✅ GTK</td><td align="center">❌</td><td align="center">❌</td><td align="center">✅</td><td align="center">❌</td><td align="center">✅</td><td align="center">Linux</td><td align="center">✅</td></tr>
    <tr><td>Geary</td><td align="center">❌ WebKitGTK</td><td align="center">✅ GTK</td><td align="center">❌</td><td align="center">❌</td><td align="center">❌</td><td align="center">❌</td><td align="center">✅</td><td align="center">Linux</td><td align="center">✅</td></tr>
    <tr><td>Superhuman</td><td align="center">❌ Chromium</td><td align="center">❌ Electron</td><td align="center">paid</td><td align="center">✅</td><td align="center">✅</td><td align="center">paid</td><td align="center">partly ⁴</td><td align="center">macOS, Windows</td><td align="center">❌</td></tr>
    <tr><td>Spark Desktop</td><td align="center">❌ Chromium</td><td align="center">❌ Electron</td><td align="center">❌ ⁵</td><td align="center">paid</td><td align="center">✅</td><td align="center"></td><td align="center">❌ ⁶</td><td align="center">macOS, Windows</td><td align="center">❌</td></tr>
    <tr><td>Notion Calendar<br><sub>calendar only</sub></td><td align="center"></td><td align="center">❌ Electron</td><td align="center">✅ through Notion</td><td align="center">add-on</td><td align="center">✅</td><td align="center">✅</td><td align="center">❌</td><td align="center">macOS, Windows</td><td align="center">❌</td></tr>
    <tr><td>Morgen<br><sub>calendar only</sub></td><td align="center"></td><td align="center">❌ Electron</td><td align="center">paid</td><td align="center">paid</td><td align="center">✅</td><td align="center">paid</td><td align="center">❌</td><td align="center">✅</td><td align="center">❌</td></tr>
  </tbody>
</table>

<sub>Checked on 2026-12-07 against each app's own site, docs, package or code; the Windows column and the AI columns, Nimbra, Penguin Mail and Flectar Mail on 2026-12-17. A blank cell is not verified. ¹ The public booking page runs on a hosted service (book.hyperbox.email) that reads the calendars you connect; your mail never goes there. ² In Nimbra's code on main; not checked in a release. ³ Godwit's main window is drawn by its own toolkit; its reader and compose window are web pages. ⁴ Superhuman keeps the inbox on your computer, but needs its paid account and keeps some data on its servers. ⁵ Spark has a command-line tool that agents can run, not an MCP server. ⁶ Spark keeps your sign-in on its servers. A cell is wrong? [Open an issue](https://github.com/daedlock/hyperbox/issues).</sub>

## More

<details>
<summary><b>Accounts and providers</b></summary>
<br>

| Provider | Sign-in | Mail | Calendar |
| --- | --- | --- | --- |
| Gmail and Google Workspace | Google sign-in or app password | IMAP, SMTP | Google Calendar |
| Outlook.com and Microsoft 365 | Microsoft sign-in | IMAP, SMTP or Microsoft Graph | Microsoft Graph |
| Fastmail | Fastmail sign-in or app password | IMAP, SMTP | CalDAV |
| iCloud | App password | IMAP, SMTP | CalDAV |
| Yahoo, AOL, Zoho, GMX, WEB.DE, Yandex | App password | IMAP, SMTP | CalDAV |
| Proton Mail | [Proton Mail Bridge](https://proton.me/mail/bridge) password | IMAP, SMTP through Bridge | — |
| Any other server | Password | IMAP, SMTP, found from your address | CalDAV, when the server publishes it |

Type your address, and Hyperbox finds the servers. For a custom domain, it reads the domain's mail records.

</details>

<details>
<summary><b>Keyboard shortcuts</b></summary>
<br>

| Navigate | | Act | | Write | |
| --- | --- | --- | --- | --- | --- |
| Next / previous | <kbd>J</kbd> <kbd>K</kbd> | Archive | <kbd>E</kbd> | Compose | <kbd>C</kbd> |
| Open / back | <kbd>Enter</kbd> <kbd>Esc</kbd> | Move to folder | <kbd>V</kbd> | Reply | <kbd>R</kbd> |
| Search | <kbd>/</kbd> | Star | <kbd>S</kbd> | Reply all | <kbd>Shift</kbd> <kbd>R</kbd> |
| Command palette | <kbd>Ctrl</kbd> <kbd>K</kbd> | Read or unread | <kbd>U</kbd> | Forward | <kbd>F</kbd> |
| Go to account 1–9 | <kbd>G</kbd> <kbd>1</kbd>–<kbd>9</kbd> | Delete | <kbd>#</kbd> | Send | <kbd>Ctrl</kbd> <kbd>Enter</kbd> |
| Mail / calendar | <kbd>G</kbd> <kbd>M</kbd> · <kbd>G</kbd> <kbd>C</kbd> | Undo | <kbd>Z</kbd> | Settings | <kbd>Ctrl</kbd> <kbd>,</kbd> |

Press <kbd>?</kbd> in the app to see every shortcut.

</details>

<a name="usage-data"></a>
<details>
<summary><b>Usage data: what Hyperbox sends</b></summary>
<br>

Anonymous usage data shows which features people use and what breaks. Never your mail.

**Turn it off:** Settings › General › Send anonymous usage data. With `DO_NOT_TRACK=1` or `HYPERBOX_NO_ANALYTICS=1`, Hyperbox sends nothing at all. Debug builds and `--demo` send nothing.

**It sends:**
- the app version, the system (OS, version, architecture, desktop, screen scale, GPU maker);
- a random install ID, linked to no account;
- your country (the server drops your IP address);
- the type of each account (Gmail, Microsoft, IMAP), never its address;
- feature use, as counts per day;
- memory use (one rounded number a day);
- which AI agent tools are called and whether Hyperbox allowed them, never what they read or wrote;
- start and sync times, crashes, hangs and error types, with code addresses, never memory contents or error text.

**It never sends:** addresses, names, subjects, mail text, search words, folder names, events, file names or URLs.

Every event is a typed value in the code, and the server drops any field it does not know. The full list: [ADR 0026](docs/adr/0026-usage-analytics.md).

</details>

## Documentation

| Document | Content |
| --- | --- |
| [User guide](docs/guide.md) | Google Calendar, AI agents (MCP), sender photos, notifications, the system theme. |
| [Install](docs/install.md) | The installer, the AUR package, the AppImage, the macOS and Windows apps, the keyring, and a source install. |
| [Release](docs/release.md) | How a release (Linux, macOS and Windows) is built and published: the secrets, the tag, the AUR. |
| [Report a bug](docs/bug-report.md) | What to put in a bug report, where the log and crash files are, and what to remove first. |
| [Security](SECURITY.md) | How to report a vulnerability in private, and what is in scope. |
| [Contributing](CONTRIBUTING.md) | The crates, the dev tools, and the rules for a good change. |
| [Decisions](docs/adr/) | Architecture decision records. |
| [Glossary](CONTEXT.md) | The words Hyperbox uses in code and UI. |

## Support Hyperbox

Hyperbox is free and open source, and it always will be. I build it alone, with no investors and no ads. If Hyperbox makes your mail a little better, a donation gives me more time to work on it: new features, faster fixes, and the costs of keeping it running. Every donation helps, big or small. Thank you!

<a href="https://paypal.me/hossamsaraya"><img src="https://img.shields.io/badge/Donate%20with%20PayPal-5a49f0?style=for-the-badge&logo=paypal&logoColor=white" alt="Donate with PayPal" height="40"></a>

## Community and support

- **Talk:** [Discord](https://discord.gg/SWndJDP7tn)
- **Report a bug:** [what to send](docs/bug-report.md)
- **Contribute:** [CONTRIBUTING.md](CONTRIBUTING.md)
- **How it is made:** by one developer with Claude Code agents, from written rules ([CLAUDE.md](CLAUDE.md)) and [decision records](docs/adr/)

## License

Hyperbox is free software under the [GNU General Public License v3.0 or later](LICENSE).

The interface uses [Geist and Geist Mono](https://github.com/vercel/geist-font), and the logo uses [Space Grotesk](https://github.com/floriankarsten/space-grotesk), all under the SIL Open Font License 1.1. Company logos are [provided by Logo.dev](https://www.logo.dev).

<br>

<p align="center">
  <img src="crates/desktop/data/icons/hicolor/64x64/apps/email.hyperbox.Hyperbox.png" width="32" height="32" alt="">
</p>
