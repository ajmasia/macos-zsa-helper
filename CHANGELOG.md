# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project
adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- Menu bar app that finds the ZSA Voyager, connects to it and shows its state, the flashed layout
  and revision, and the active layer live. It reconnects after unplugging the keyboard and after the
  Mac wakes up, and reports unsupported keyboards and firmware not built by Oryx.
  While Keymapp is open it keeps the keyboard for itself: the menu says so, and the app reconnects
  when Keymapp is closed.
- The layout flashed on the keyboard is loaded from Oryx and saved, so it works offline afterwards. If
  Oryx cannot be reached, Keymapp's copy or an older revision is used, and the menu says when it is
  out of date. The menu shows the names of the layout and its layers, and *Refresh Layout* downloads
  it again.
- An icon of its own for the menu bar and the app: half a split keyboard.
