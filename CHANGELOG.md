# Changelog

All notable changes to Cáptalo are recorded here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versions follow the rules in [the release playbook](docs/release/release-playbook.md#versions): `X.Y.Z` for production and `X.Y.Z-beta.N` for betas.

## [Unreleased]

## [1.0.2-beta.2] - 2026-12-19

1.0.2-beta.2 (build 6)

Local test candidate. Compare it with the published beta using `git diff v1.0.2-beta.1...develop`.

### Fixed

- Fixed the reading order of a three-by-three borderless ferry timetable that macOS 27.2.1 reported as two rows and two columns in Preview. The first route’s payment terms now come before the second route.
- Preparing speech from OCR table cells now preserves numeric signs in values such as `>30`, `>= $30`, `- USD 30` and `> US$30`.

## [1.0.2-beta.1] - 2026-12-15

1.0.2-beta.1 (build 5)

### Changed

- Cáptalo can skip cleanup when a selection is a single ASCII paragraph that starts with a letter and uses simple spacing and punctuation. Speech speed and screen recognition are unchanged.

## 1.0.0 (unpublished candidate) - 2026-12-11

Build 4 was tested locally. The last published build before 1.0.2-beta.1 was 1.0.0-beta.3.

## [1.0.0-beta.3] - 2026-11-25

Build 3.

### Added

- The menu-bar panel footer shows the version, for example `v1.0.0 beta 2`. Hover over it to see the commit, build type and build date.
- `Scripts/set-version` sets the version and build number for each release and checks that a built app carries them.

### Fixed

- Reading a screen region on macOS 26: text in two aligned columns is read column by column, and a borderless table of sentences is read row by row.
- Reading a screen region on macOS 27: a table cell wider than the table that macOS reports is no longer read twice.

### Removed

- The unused network access entitlement. Reading, text recognition and speech stay on the Mac.

## [1.0.0-beta.2] - 2026-11-23

Build 2, commit `aa8e817`.

### Fixed

- The repeated Screen Recording setup prompt. If macOS still reports that screen access is off after a request, Cáptalo offers **Open Settings**. You can continue to read selected text without screen access.

## [1.0.0-beta.1] - 2026-11-22

Build 1, commit `bb97faa`. The build record includes uncommitted changes.

### Added

- First Cáptalo beta: reads selected text and text in a screen region aloud on your Mac, on macOS 26 or later.

[Unreleased]: https://github.com/juan294/captalo/compare/v1.0.2-beta.1...develop
[1.0.2-beta.2]: docs/plans/2026-12-19-borderless-table-order-notes.md#checks-and-findings
[1.0.2-beta.1]: https://github.com/juan294/captalo/compare/v1.0.0-beta.3...v1.0.2-beta.1
[1.0.0-beta.3]: https://github.com/juan294/captalo/compare/v1.0.0-beta.2...v1.0.0-beta.3
[1.0.0-beta.2]: https://github.com/juan294/captalo/compare/v1.0.0-beta.1...v1.0.0-beta.2
[1.0.0-beta.1]: https://github.com/juan294/captalo/releases/tag/v1.0.0-beta.1
