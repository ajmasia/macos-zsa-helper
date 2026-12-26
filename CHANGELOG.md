# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project
adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.2.0] - 2026-12-26

### Added

- Opening the app again from Applications or Spotlight while it runs shows the preferences. They also open the first
  time the app is used.
- *Shortcuts* tab in the preferences, with the shortcuts of the active Karabiner-Elements profile and the most useful ones
  of macOS, read from the Mac, and a search by name or by keys. Option + / opens it, and it can be
  changed. The app only reads them.
- The shortcuts of the list can be renamed or hidden, and others added by hand with their keys, name and group. The app
  only shows them.
- Each shortcut of the list says which keys to press on the Voyager, such as *Space + A + H*, from the layout flashed on
  it, with its layers, held keys and combos.
- The *Status* tab shows the version of the app.

### Changed

- The preferences are larger, and Escape closes them.

## [0.1.1] - 2026-12-26

### Added

- With Homebrew, the `zsa-helper` command puts the app in the Applications folder, so that it is among the other apps and
  Spotlight finds it, and updates it there. `zsa-helper remove` takes it away.

### Fixed

- *Open at login* failed with "Operation not permitted" once the app was in another folder, as after installing it
  another way. The app has a new identifier for that, `dev.ajmasia.macos-zsa-helper`, and moves the settings to it.
  Switch on *Open at login* again if you used it in 0.1.0.
- Two copies of the app in different folders could be open at once. Now the second one closes by itself.
  A copy of 0.1.0 does not know about this: remove it if you have one in another folder.

## [0.1.0] - 2026-12-26

First release, with the features of [version 0.6.0 of the GNOME extension][gnome] adapted to macOS.
An unofficial project, not affiliated with ZSA Technology Labs.

### Added

- Menu bar app that finds the ZSA Voyager, connects to it and shows its state, the flashed layout
  and revision, and the active layer live. It reconnects after unplugging the keyboard and after the
  Mac wakes up, and reports unsupported keyboards and firmware not built by Oryx.
  While Keymapp is open it keeps the keyboard for itself: the menu bar says so, and the app reconnects
  when Keymapp is closed.
- The layout flashed on the keyboard is loaded from Oryx and saved, so it works offline afterwards. If
  Oryx cannot be reached, Keymapp's copy or an older revision is used, and the menu bar says when it
  is out of date. It also shows the names of the layout and its active layer, and *Refresh Layout*
  downloads it again.
- Overlay with the active layer: it appears while a layer key is held, on the screen in use, with the
  labels and the shape of the keyboard, and hides when returning to the base layer. The base layer is
  the one the keyboard rests on, also when it is turned on with a combo. Control + Option + Command +
  K, or *Pin overlay* in the menu bar, keeps it open.
- Panel in the menu bar with the state of the keyboard and what is used most: pinning the overlay, showing
  it on its own, its opacity and its size.
- Settings window: the shortcut, when the overlay shows and its delays, its opacity and size, the base
  layer, the layers that never show the overlay on their own, and opening the app at login. The menu
  bar can show the name of the active layer, except for those layers. A Status tab details the
  keyboard and its layout.
- A key of the keyboard, chosen in the settings, shows for a moment a layer that never does on its own, such
  as the one the Navigator turns on.
- The overlay lights up the keys while they are pressed, except in password fields. This can be switched off.
  It also shows a light on the Caps Lock key while it is on, and draws the Navigator, lit up while its layer
  is on.
- The base layer comes back when the keyboard returns after losing power, instead of starting on its first
  layer. This can be switched off, and nothing is saved on the keyboard.
- The overlay hides at once when a key of the keyboard takes a screenshot, also when it is pinned. This can be
  switched off.
- The overlay can be placed at six positions and on a chosen screen, or dragged anywhere, also to another screen.
  Its place is remembered, and *Reset* undoes it. While the chosen screen is not connected, it shows on the main one.
- *Show keys only* hides the panel behind the keys and keeps the name of the layer between the halves.
- An icon of its own for the menu bar and the app: half a split keyboard.
- Installation from the repository, with one command, or with Homebrew.

[gnome]: https://github.com/ajmasia/gnome-shell-extension-zsa-helper
[Unreleased]: https://github.com/ajmasia/macos-zsa-helper/compare/v0.2.0...HEAD
[0.2.0]: https://github.com/ajmasia/macos-zsa-helper/compare/v0.1.1...v0.2.0
[0.1.1]: https://github.com/ajmasia/macos-zsa-helper/compare/v0.1.0...v0.1.1
[0.1.0]: https://github.com/ajmasia/macos-zsa-helper/releases/tag/v0.1.0
