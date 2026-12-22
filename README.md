# Cáptalo

Hear selected text and screen regions aloud on your Mac.

[![CI on develop](https://github.com/juan294/captalo/actions/workflows/ci.yml/badge.svg?branch=develop)](https://github.com/juan294/captalo/actions/workflows/ci.yml?query=branch%3Adevelop)
[![Apache 2.0 license](https://img.shields.io/badge/license-Apache%202.0-blue)](LICENSE)

Use a shortcut to listen to a selection, or drag around text you cannot select, such as a scanned page. Text recognition and speech run on your Mac.

<a href="https://chapa.thecreativetoken.com/u/juan294"><img src="https://chapa.thecreativetoken.com/u/juan294/badge.svg" alt="Juan González’s Chapa impact badge" width="100%" /></a>

## Get started

Cáptalo is in beta. [Download the notarized DMG for 1.0.2-beta.2 and read the known issues](https://github.com/juan294/captalo/releases/tag/v1.0.2-beta.2). You need macOS 26 or later on Apple silicon. Quit any running copy of Cáptalo, open the DMG and drag Cáptalo into Applications. Then open the app and follow Setup in its menu-bar panel.

This beta can read ambiguous columns and tables in the wrong order. Draw the region around one column or section at a time.

| Action | Default shortcut |
| --- | --- |
| Read selected text | Control-Option-S |
| Read a screen region | Control-Option-A |
| Stop reading | Control-Option-X |

## Documentation

- [Project briefing](docs/briefing.md) and [developer setup](AGENTS.md#verification)
- [Beta 1 test results and known limits](docs/release/2026-12-19-core-reader-acceptance.md)
- [Release procedure](docs/release/release-playbook.md) and [changelog](CHANGELOG.md)

## License

Cáptalo is an independent fork of [Sotto by Shreysid](https://github.com/Shreysid/Sotto). See the [upstream README](docs/upstream/Sotto-README.md), [Apache License 2.0](LICENSE), and [third-party notices](THIRD_PARTY_NOTICES.md).
