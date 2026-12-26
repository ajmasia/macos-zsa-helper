<div align="center">

<img src="docs/images/logo.png" width="128" alt="The icon of the app: half a split keyboard">

# ZSA Helper for macOS

[![Version](https://img.shields.io/github/v/tag/ajmasia/macos-zsa-helper?sort=semver&label=version)](CHANGELOG.md)
[![CI](https://github.com/ajmasia/macos-zsa-helper/actions/workflows/ci.yml/badge.svg)](https://github.com/ajmasia/macos-zsa-helper/actions/workflows/ci.yml)
[![License: GPL-3.0-or-later](https://img.shields.io/github/license/ajmasia/macos-zsa-helper)](LICENSE)
[![macOS 15 or later](https://img.shields.io/badge/macOS-15_or_later-000000?logo=apple&logoColor=white)](#requirements)
[![Swift 6.1](https://img.shields.io/badge/Swift-6.1-F05138?logo=swift&logoColor=white)](Package.swift)
[![ZSA Voyager](https://img.shields.io/badge/keyboard-ZSA_Voyager-1a1a1a)](https://www.zsa.io/voyager)

</div>

A menu bar app that shows a floating overlay with the characters of the **active layer** of your
[ZSA Voyager](https://www.zsa.io/voyager). It is meant to help while you learn your layers: hold a
layer key, or press a shortcut, and see what every key does right now.

It is the macOS counterpart of
[ZSA Helper for GNOME Shell](https://github.com/ajmasia/gnome-shell-extension-zsa-helper).

> [!IMPORTANT]
> **This is an unofficial, community project.** It is not affiliated with, endorsed by or supported by
> ZSA Technology Labs. Please do not ask ZSA for help with it: [open an issue here][issues]. See the
> [disclaimer](#disclaimer).

![The overlay showing a layer](docs/images/overlay-main.png)

## Features

- **Live layer overlay.** Reads the active layer straight from the keyboard and draws it with the
  Voyager's real geometry. It never takes focus, clicks go through it, and it also shows over
  full-screen apps.
- **Shows up when you need it.** It appears while you hold a layer key and fades out when you
  return to the base layer. `⌃⌥⌘K` pins it open.
- **Knows your base layer.** It is the one the keyboard rests on, so a layout can have one for each
  system. When the keyboard loses power, the app turns that layer on again.
- **Quiet layers.** Choose which layers show the overlay on their own, for example to keep the
  Navigator's layer from popping it up. A key of your choice shows them for a moment.
- **Your real layout.** The keyboard reports which Oryx layout and revision it runs. The app
  downloads that revision from Oryx and saves it, and follows along after flashing a new one.
- **Readable keys.** Hold actions appear under the tap action. Keys that fall through to the base
  layer are dimmed. Your custom Oryx labels are kept, and modifiers use the Mac symbols.
- **Key highlighting.** Every key you press lights up in its place, except in password fields.
- **Navigator support.** A ZSA Navigator, trackpad or trackball, appears next to its half and lights
  up while its layer is on.
- **Caps Lock.** Its key shows a green light while it is on.
- **Out of your screenshots.** It hides when a key of the keyboard takes one.
- **Movable.** Six positions, or drag it anywhere, also to another screen.
- **Panel or just the keys.** *Show keys only* hides the panel behind the keys.

![Pressed keys highlighted on the overlay](docs/images/overlay-pressed.png)

![The overlay with Show keys only on](docs/images/overlay-keys-only.png)

## How it works

```
 ┌──────────────── ZSA Voyager (Oryx firmware) ─────────────────┐
 │  raw HID interface (usage page 0xFF60), not the typing one   │
 └──────┬───────────────────────────────────────────────────────┘
        │ 1. the app asks for the protocol and firmware versions, then pairs
        │ 2. the keyboard answers "aOa9o/nlzDl9" (flashed layout/revision)
        │ 3. from then on it reports layer changes and key presses (row, column)
        ▼
 ┌─────────────────────────── ZSA Helper ───────────────────────────────┐
 │ ZSAHelperCore   pure, tested logic: protocol, layouts, labels,       │
 │                 geometry, when the overlay shows and where           │
 │ ZSAHelper       IOKit, the overlay (AppKit) and the settings         │
 │                 (SwiftUI)                                            │
 │                                                                      │
 │ The layout is loaded from:                                           │
 │   1) the saved copies   ~/Library/Application Support/               │
 │                         dev.ajmasia.zsa-helper/Layouts               │
 │   2) the Oryx API       https://oryx.zsa.io/graphql                  │
 │   3) Keymapp's copy, or an older revision, without a network         │
 └──────────────────────────────────────────────────────────────────────┘
```

**What it does not do:**

- It asks for no macOS permission, and never reads what you type with other keyboards.
- Key presses only light up keys: they are never saved, logged or sent anywhere.
- It never changes the configuration of the keyboard. The only thing it does to it is turning the base
  layer on again, which saves nothing and can be switched off.
- It only reads your layout from Oryx, without your account.

## Requirements

To use it:

- macOS 15 or later.
- A ZSA Voyager connected by USB and flashed with an [Oryx](https://configure.zsa.io) layout. Other
  keyboards, and firmware not built by Oryx, do not work.
- [Keymapp](https://www.zsa.io/flash) closed: while it is open it keeps the keyboard for itself. ZSA
  Helper says so, and goes on when you close it. You do not need to have it installed.
- Network access the first time each layout revision is used. Afterwards it works offline.
- No macOS permission: neither Accessibility nor Input Monitoring.

To build it, also with Homebrew, as the app is not signed with an Apple developer account and is built on
your Mac:

- The Command Line Tools with Swift 6.1 or later (`xcode-select --install`), or Xcode 16.3 or later.

## Install

### Homebrew

```bash
brew install ajmasia/tap/zsa-helper
zsa-helper
```

`zsa-helper` puts the app in `/Applications` and opens it. Afterwards, open it like any other app. To update it:

```bash
brew upgrade zsa-helper
zsa-helper
```

### From the repository

```bash
git clone https://github.com/ajmasia/macos-zsa-helper.git
cd macos-zsa-helper
scripts/install.sh
```

It builds the app, puts it in `/Applications` and opens it. Run it again after `git pull` to update.

### Uninstall

Switch off *Open at login* and quit the app from its panel. Then move it from `/Applications` to the Trash or,
with Homebrew:

```bash
zsa-helper remove
brew uninstall zsa-helper
```

To remove also its settings and saved layouts:

```bash
defaults delete dev.ajmasia.macos-zsa-helper
rm -r ~/Library/Application\ Support/dev.ajmasia.zsa-helper
```

## Usage

- **Hold a layer key:** the overlay appears after 150 ms and hides 300 ms after you return to the base
  layer.
- **`⌃⌥⌘K`:** pins or unpins the overlay.
- **Menu bar:** a click on the icon opens a panel with the state of the keyboard, pinning, opacity and
  size. *Preferences…* (`⌘,`) has the rest.
- **`⌥/`:** opens the list of shortcuts, ready to search by name or by keys (`half`, `cmd 1`). It has the ones of
  your active Karabiner-Elements profile and the most useful ones of macOS. Press it again, or Escape, to close it.
  The menu of each line renames or hides it, and **+** adds one of your own. Its keys can be recorded or written
  (`cmd shift k`), and the app only shows it: it does nothing when you press them.
  Under each name are the keys to press on your Voyager, such as *Space + A + H*, called by what they type on the base
  layer: hold them in that order and tap the last one. *At once* is a combo.
- **Open the app again** from Applications or Spotlight: it shows the preferences, also when the icon is hidden
  behind the notch.

| Setting | Default |
|---|---|
| **General** | |
| Open at login | Off |
| Pin shortcut | `⌃⌥⌘K` |
| Shortcut of the list of shortcuts | `⌥/` |
| Show it while a layer is active | On |
| Show after / hide after | 150 ms / 300 ms |
| Hide when taking a screenshot | On, for keys with `⌘⇧3`, `⌘⇧4` or `⌘⇧5` in Oryx |
| Bring back the base layer | On |
| **Layers** | |
| Base layer | Automatic: the one the keyboard rests on |
| Show these layers | All |
| Show a hidden layer for a moment | No key, 3 s |
| **Appearance** | |
| Opacity / size | 92 % / 100 % |
| Show keys only | Off |
| Light up pressed keys | On |
| Position | Bottom center, or *Custom* after dragging it |
| Screen | The one in use |
| Move by dragging | Off. When on, the overlay takes clicks |
| Menu bar | Icon, the active layer, or both |

The layers are chosen for each Oryx layout.

## Troubleshooting

Start with the panel of the menu bar, which says what is wrong. The **Status** tab of the preferences has
the details of the keyboard and its layout.

| Message | What to do |
|---|---|
| *Looking for your ZSA keyboard…* | Check the USB cable. The app reconnects by itself. |
| *Keymapp is using the keyboard* | Close Keymapp. |
| *Layout … is not available, check the network* | There is no saved copy and Oryx cannot be reached. Connect to the network, then use *Refresh Layout* in the panel. |
| *Out of date: revision … could not be loaded* | An older revision is shown meanwhile. Same solution. |
| *Oryx did not return layout …* | Check that the layout is still in your Oryx account, or flash it again. |
| *This firmware is not an Oryx layout* | There is no layout to download. |
| *… is not supported, only the Voyager is* | Another ZSA keyboard is connected. |

- ***Open at login* says "Operation not permitted":** it is version 0.1.0, which fails once the app is in another
  folder. Update it and switch it on again. Your settings are kept.
- **Logs:** `log show --last 1h --predicate 'subsystem == "dev.ajmasia.zsa-helper"'`. They have neither
  key presses nor layers.

**Known limitations:**

- The keys of the Voyager for a shortcut do not count layers that stay on by themselves or are only for the next key, nor `fn`, which Oryx does not
  have. When two ways are as short, only one is shown.
- The list of shortcuts does not say when one of Karabiner only works with some keyboards or apps.
- Labels assume a US keyboard layout in macOS.
- Transparent keys show the base layer, and then the first one. Other layers in between are not known.
- With `⌘⇧5`, a pinned overlay comes back while the toolbar is still open.
- The base layer is not brought back with firmware from before protocol 6. Flash the layout again from Oryx
  to update it.

## Development

| Command | What it does |
|---|---|
| `swift test` | Tests of the logic. They need no keyboard |
| `swiftlint --strict` | Style, as in CI |
| `scripts/make-app.sh` | Builds `build/ZSA Helper.app` |
| `scripts/install.sh` | Builds it and installs it in `/Applications` |
| `scripts/zsa-helper` | The command of Homebrew, also used by `install.sh` |
| `scripts/screenshots.sh` | Draws the images of this page again |
| `scripts/make-icon.sh` | Draws the icon of the app again |

| Path | Contents |
|---|---|
| `Sources/ZSAHelperCore/` | Logic, with no AppKit or IOKit: Oryx protocol, layouts, labels, geometry, visibility, placement and settings |
| `Sources/ZSAHelper/` | The app: connection to the keyboard, overlay, menu bar and preferences |
| `Tests/` | Tests of the core, with sample layouts |

Changes are in the [changelog](CHANGELOG.md), and versions follow
[Semantic Versioning](https://semver.org).

## Disclaimer

ZSA Helper is an independent project, made by a user of the Voyager. It has no relation with ZSA Technology
Labs, which has neither reviewed nor approved it. ZSA, Voyager, Navigator, Oryx and Keymapp are names of
ZSA and its products, and belong to their owner. They are only used here to say what the app works with.

The app talks to the keyboard with the protocol of ZSA's published firmware, and reads layouts from the public
Oryx API. Either can change without notice and stop it from working. It comes with no warranty, as its
[license](LICENSE) says.

For the official tools, see [zsa.io](https://www.zsa.io).

## License

[GPL-3.0-or-later](LICENSE)

[issues]: https://github.com/ajmasia/macos-zsa-helper/issues
