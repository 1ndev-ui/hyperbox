<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/banner-dark.png">
    <source media="(prefers-color-scheme: light)" srcset="docs/images/banner-light.png">
    <img src="docs/images/banner-dark.png" alt="hyperbox. Hyper fast email client for the modern human, written in Rust. Free and open source. For Linux and macOS. Under it, the Hyperbox window: the sidebar with three accounts, the Unified Inbox and an open thread." width="880">
  </picture>
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0--or--later-5a49f0?style=flat-square" alt="License: GPL-3.0-or-later"></a>
  <img src="https://img.shields.io/badge/platform-Linux%20%C2%B7%20macOS-5a49f0?style=flat-square&logo=linux&logoColor=white" alt="Platform: Linux and macOS">
  <img src="https://img.shields.io/badge/Rust-2024-5a49f0?style=flat-square&logo=rust&logoColor=white" alt="Rust 2024 edition">
  <img src="https://img.shields.io/badge/Qt-6%20%C2%B7%20QML-5a49f0?style=flat-square&logo=qt&logoColor=white" alt="Qt 6 and QML">
  <a href="https://discord.gg/SWndJDP7tn"><img src="https://img.shields.io/badge/Discord-community-5a49f0?style=flat-square&logo=discord&logoColor=white" alt="Discord: the Hyperbox community"></a>
</p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="#features">Features</a> ·
  <a href="#screenshots">Screenshots</a> ·
  <a href="#how-hyperbox-compares">Compare</a> ·
  <a href="#documentation">Docs</a> ·
  <a href="https://discord.gg/SWndJDP7tn">Discord</a>
</p>

<br>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/dark-film.webp">
  <source media="(prefers-color-scheme: light)" srcset="docs/images/light-film.webp">
  <img src="docs/images/dark-film.webp" alt="The first start of Hyperbox: Add your first account, the address, the provider found, the app password, the checks, Getting your mail, and the Unified Inbox with three accounts.">
</picture>

<p align="center">Every account in one calm window, with a calendar and booking links.<br>Your mail stays on your computer, and there is no Hyperbox server between you and your mail.</p>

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

For Linux (x86_64) and macOS (Apple silicon). The app then updates itself. On Arch Linux: `yay -S hyperbox-bin`. Or download the AppImage or the DMG from the [releases page](https://github.com/daedlock/hyperbox/releases). The steps for each system, the first open on a Mac and the keyring on tiling window managers are in the [install guide](docs/install.md).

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
    <td valign="top"><b>At home on your desktop</b><br>Your desktop's accent color, light and dark mode, 10 themes, native Wayland, a tray icon.</td>
    <td valign="top"><b>Every action has a key</b><br><kbd>Ctrl</kbd>+<kbd>K</kbd> opens the command palette, and <kbd>?</kbd> shows every shortcut.</td>
  </tr>
</table>

## Screenshots

<table>
  <tr>
    <td width="50%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/images/dark-calendar.png">
        <source media="(prefers-color-scheme: light)" srcset="docs/images/light-calendar.png">
        <img src="docs/images/dark-calendar.png" alt="The calendar week view with events from three accounts.">
      </picture>
      <p align="center"><b>Calendar.</b> Every account's calendars in one week.</p>
    </td>
    <td width="50%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/images/dark-booking.png">
        <source media="(prefers-color-scheme: light)" srcset="docs/images/light-booking.png">
        <img src="docs/images/dark-booking.png" alt="Booking settings: the booking link, three event types and the hours.">
      </picture>
      <p align="center"><b>Booking.</b> Your link, your event types, your hours.</p>
    </td>
  </tr>
  <tr>
    <td width="50%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/images/dark-palette.png">
        <source media="(prefers-color-scheme: light)" srcset="docs/images/light-palette.png">
        <img src="docs/images/dark-palette.png" alt="The command palette over an open thread, with Reply, Archive and Move to folder.">
      </picture>
      <p align="center"><b>Command palette.</b> Every action, one key away.</p>
    </td>
    <td width="50%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/images/dark-settings.png">
        <source media="(prefers-color-scheme: light)" srcset="docs/images/light-settings.png">
        <img src="docs/images/dark-settings.png" alt="Appearance settings: mode, layout, motion and the themes.">
      </picture>
      <p align="center"><b>Appearance.</b> Your desktop's colors or one of 10 themes, in three layouts.</p>
    </td>
  </tr>
</table>

## How Hyperbox compares

Every other client on this list shows mail in a browser engine: Chromium, WebKit or Gecko. Hyperbox lays out HTML mail with [litehtml](https://github.com/litehtml/litehtml) and draws it on the GPU itself, in the same frames as the rest of the window.

| | No browser inside<br><sub>HTML mail without Chromium, WebKit or Gecko</sub> | Native app<br><sub>not Electron or a web page</sub> | Mail | Calendar | Booking links | Your mail stays on your computer<br><sub>works offline</sub> | Linux | macOS | Free and open source |
| --- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Hyperbox** | ✅ | ✅ Qt Quick | ✅ | ✅ | ✅ ¹ | ✅ | ✅ | ✅ | ✅ GPL |
| Thunderbird | ❌ Gecko | ❌ | ✅ | ✅ | paid web service | ✅ | ✅ | ✅ | ✅ |
| Evolution | ❌ WebKitGTK | ✅ GTK | ✅ | ✅ | ❌ | ✅ | ✅ | ❌ | ✅ |
| KMail | ❌ Qt WebEngine | ✅ Qt Widgets | ✅ | in Kontact | ❌ | ✅ | ✅ | ❌ | ✅ |
| Geary | ❌ WebKitGTK | ✅ GTK | ✅ | ❌ | ❌ | ✅ | ✅ | ❌ | ✅ |
| Mailspring | ❌ Chromium | ❌ Electron | ✅ | ✅ | ❌ | ✅ | ✅ | ✅ | ✅ |
| Godwit | ❌ system web view | ✅ ² | ✅ | ❌ | ❌ | ✅ | ✅ | ✅ | ✅ |
| Superhuman | ❌ Chromium | ❌ Electron | ✅ | ✅ | paid | partly ³ | ❌ | ✅ | ❌ |
| Spark Desktop | ❌ Chromium | ❌ Electron | ✅ | ✅ | | ❌ ⁴ | ❌ | ✅ | ❌ |
| Notion Calendar | | ❌ Electron | ❌ | ✅ | ✅ | ❌ | ❌ | ✅ | ❌ |
| Morgen | | ❌ Electron | ❌ | ✅ | paid | ❌ | ✅ | ✅ | ❌ |

<sub>Checked on 2026-12-07 against each app's own site, docs or package. ¹ The public booking page runs on a hosted service (book.hyperbox.email) that reads the calendars you connect; your mail never goes there. ² Godwit's main window is drawn by its own toolkit; its reader and compose window are web pages. ³ Superhuman keeps the inbox on your computer, but needs its paid account and keeps some data on its servers. ⁴ Spark keeps your sign-in on its servers. A cell is wrong? [Open an issue](https://github.com/daedlock/hyperbox/issues).</sub>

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

Hyperbox sends anonymous usage data, so its developer can see which features people use and what breaks. It never sends your mail. Turn it off in **Settings › General › Send anonymous usage data**; the first start tells you where the switch is. Set `DO_NOT_TRACK=1` or `HYPERBOX_NO_ANALYTICS=1` in your environment, and Hyperbox sends nothing at all.

What it sends:
- the app version and your system: Linux or macOS, its version and architecture, the desktop, the screen scale and the GPU maker;
- a random install ID, linked to no account (turn the switch off and on, and you get a new one);
- your country (the server reads it, then drops your IP address);
- the type of each account you add (Gmail, Microsoft, IMAP), never its address or domain;
- which features you use, as counts per day;
- the start time, sync times, crashes, hangs and error types, never error text. A crash, a hang or a panic goes with its stack: the code addresses of the functions that ran, the libraries that hold them (file name and build ID), the names of library functions and the last events before it, never memory contents. An error goes with its place in Hyperbox's code.

It never sends an address, a name, a subject, mail text, search words, a folder name, a calendar event, a file name or a URL. Every event is a typed value in the code, so the app cannot send anything else, and the usage data server drops any field it does not know. The events wait in a queue and go in small batches, one or two requests on a normal day. Debug builds and `--demo` send nothing. The full list is in [ADR 0026](docs/adr/0026-usage-analytics.md).

</details>

<details>
<summary><b>Build from source</b></summary>
<br>

You need Rust 1.89 or later, Qt 6 with Qt Quick and Qt Multimedia, and clang. On Arch Linux:

```sh
sudo pacman -S --needed base-devel git clang rustup sqlite \
    qt6-base qt6-declarative qt6-shadertools qt6-svg qt6-multimedia
rustup default stable
git clone https://github.com/daedlock/hyperbox.git && cd hyperbox
cargo run --release -- --demo     # demo accounts; never touches your real data
cargo run --release               # your own mail
```

The build uses [sccache](https://github.com/mozilla/sccache): install it with `cargo install sccache --locked`, or build without it with `export CARGO_BUILD_RUSTC_WRAPPER=""`. The first build compiles the Qt bindings and takes several minutes. To start a source build from your launcher, with notifications and the tray icon, follow [Install a source build](docs/install.md#install-a-source-build-for-your-user). The dev tools, the dev profile that runs beside an installed Hyperbox, and the sign-in clients for Google and Microsoft are in [CONTRIBUTING.md](CONTRIBUTING.md).

</details>

## Documentation

| Document | Content |
| --- | --- |
| [User guide](docs/guide.md) | Google Calendar, AI agents (MCP), sender photos, notifications, the system theme. |
| [Install](docs/install.md) | The installer, the AUR package, the AppImage, the keyring, and a source install. |
| [Release](docs/release.md) | How a release (Linux and macOS) is built and published: the secrets, the tag, the AUR. |
| [Report a bug](docs/bug-report.md) | What to put in a bug report, where the log and crash files are, and what to remove first. |
| [Security](SECURITY.md) | How to report a vulnerability in private, and what is in scope. |
| [Contributing](CONTRIBUTING.md) | The crates, the dev tools, and the rules for a good change. |
| [Decisions](docs/adr/) | Architecture decision records. |
| [Glossary](CONTEXT.md) | The words Hyperbox uses in code and UI. |

## Community and support

Ask a question or share an idea on [Discord](https://discord.gg/SWndJDP7tn). Bug reports, ideas and pull requests are welcome: read [CONTRIBUTING.md](CONTRIBUTING.md) first, and [docs/bug-report.md](docs/bug-report.md) for a bug.

Hyperbox is made by one developer with Claude Code agents. The agents work from written rules ([CLAUDE.md](CLAUDE.md)), the decisions in [`docs/adr/`](docs/adr/) and typed contracts between the crates, and every change goes through a pull request that lists the checks that ran.

## License

Hyperbox is free software under the [GNU General Public License v3.0 or later](LICENSE).

The interface uses [Geist and Geist Mono](https://github.com/vercel/geist-font), and the logo uses [Space Grotesk](https://github.com/floriankarsten/space-grotesk), all under the SIL Open Font License 1.1. Company logos are [provided by Logo.dev](https://www.logo.dev).

<br>

<p align="center">
  <img src="crates/desktop/data/icons/hicolor/64x64/apps/email.hyperbox.Hyperbox.png" width="32" height="32" alt="">
</p>
