# Changelog

All notable changes to `suncoke/semver` are documented here. The format
follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## Unreleased — 2026-12-05（12 月初审驳回后的范围语义修复）

12 月初审驳回理由：生态库已覆盖核心范围能力、申报未建立实质差异；
已承诺的范围判空会遗漏合法预发布版本。本次修复以 node-semver
（`semver@7.8.6`）为标准答案，用差分 harness 逐行核过（111 个范围 ×
960 个版本、29 组交集、20 组包含、33 个非法范围，修复后全部一致）。
有效源码 1542 行，66 个测试全部通过。

### Fixed

- `is_empty` 由候选采样改为区间 + 预发布准入精确判定：`<1.2.3`、
  `<2.0.0`、`<=1.2.x-alpha` 不再误判为空（见证 `0.0.0`），
  `>1.2.3-alpha <1.2.3-alpha.1` 不再误判为空（见证 `1.2.3-alpha.0`）。
- `contains` 的预发布准入判定改为精确判定：`*` 不再误判为包含
  `1.2.3-alpha`。
- 范围解析收紧：拒绝无 minor 的部分版本预发布后缀（`1.x-alpha`、
  `x-alpha`、`1.*-alpha`）、通配符后的数字（`1.*.3`、`*.3`）、空 /
  畸形构建元数据（`1.2.3+`、`1.2.3+build..x`）；放宽：接受前导小写
  `v`（`v1.2.3`）与运算符后的空格（`>= 1.2.3`）。版本解析同步接受
  一个前导小写 `v`，`V` 与 `vv` 仍拒绝。

### Added

- 14 个回归测试（`review_test.mbt`），每个反例都以评审指出的问题
  类别命名；另有 1 个 `v` 前缀测试。
- README 与申报书新增 moondepsolve v0.3.1 对照表（2026-12-05 逐项
  核实其公开 API 表与 4 个源文件）与 12 行输入输出语义表。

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
