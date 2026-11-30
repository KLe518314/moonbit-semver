# Changelog

All notable changes to `suncoke/semver` are documented here. The format
follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## 0.1.0 — 2026-11-30

Initial release, built for the 2026 MoonBit Hackathon (November round,
new-project track).

### Added

- Strict SemVer 2.0.0 parsing: `major.minor.patch[-prerelease][+build]`,
  rejecting leading zeroes, empty identifiers and illegal characters with
  human-readable errors.
- Full precedence comparison per SemVer 2.0.0 item 11, including the
  semver.org reference ordering chain; numeric identifiers compare by value
  without overflow, and build metadata is ignored for precedence.
- node-semver style ranges: exact versions, `>` / `>=` / `<` / `<=`,
  partial versions, wildcards (`1.2.x`, `*`), caret (`^`) and tilde (`~`)
  ranges, hyphen ranges (`1.2.3 - 2.3.4`), AND sets and `||` unions.
- node-semver pre-release admission rule: a pre-release version is admitted
  only when some comparator in the set names a pre-release with the same
  `major.minor.patch`.
- `max_satisfying`: pick the highest version satisfying a range.
- Demo program under `cmd/main` (`moon run cmd/main`).
- 17 tests covering parsing, precedence, ranges and internal helpers.
