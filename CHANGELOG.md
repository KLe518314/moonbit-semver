# Changelog

All notable changes to `suncoke/semver` are documented here. The format
follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## 0.2.0 — 2026-12-03

December-round release for the 2026 MoonBit Hackathon: the November
submission was rejected in preliminary review because the library had
only 687 effective lines of MoonBit source (the threshold is 1001),
so this release adds the missing substance — real features, not
padding. Effective source is now 1489 lines; 51 tests pass.

### Added

- Version bumping, npm `semver.inc` style: `bump_major` / `bump_minor`
  / `bump_patch` / `bump_prerelease` / `next_prerelease(tag)` /
  `bump_build`, plus `with_prerelease` / `with_build` (validated),
  `clear_prerelease` / `clear_build`. Numeric pre-release identifiers
  are incremented as digit strings, so arbitrarily long numbers never
  overflow (`rc.99999999999999999999` becomes `rc.100000000000000000000`).
- Range algebra: `Range::intersect`, `Range::union`, `Range::is_empty`,
  `Range::contains`, and `min_satisfying` (the counterpart of
  `max_satisfying`). Intersection preserves node-semver's pre-release
  admission rule: a pre-release is admitted only when both sides admit
  it, so `>=1.2.3-alpha` intersected with `>=1.0.0` collapses to
  `>=1.2.3` instead of wrongly admitting `1.2.3-beta`.
- Version comparison completion: `eq` / `ne` / `le` / `ge`,
  `compare_to`, `is_stable`, the checked constructor
  `Version::from_parts` (validates components and identifiers), and
  `Version::sort` (ascending by SemVer precedence).
- CLI subcommands in `cmd/main` (`moon run cmd/main -- bump 1.2.3 minor`,
  `satisfies`, `range ... intersect|union|empty|contains`); the
  no-argument demo now also shows bumping, range algebra and sorting.
- 28 new tests (51 total) covering bumps, range algebra, emptiness
  edge cases (including pre-release-only intervals such as
  `>1.2.3 <1.2.4`), containment with pre-release admission, and
  validated construction.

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
