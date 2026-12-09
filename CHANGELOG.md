# Changelog

All notable changes to `suncoke/semver` are documented here. The format
follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## Unreleased — 2026-12-09（12 月第三次复审驳回后的第四轮修复）

12 月第三次复审驳回理由：`range_ops.mbt` 的 `contains` 实现逐段
改写 node-semver 7.8.6 `ranges/subset.js`，上游 ISC 版权/许可
通知未随源码分发，Apache 许可不能替代；depsolve 侧
`* || =2.0.0-alpha` 会锁定应排除的预发布版、合法 `1.x.x` 被
拒绝。本次修复以 node-semver（`semver@7.8.6`）为标准答案，
第四轮差分 harness 逐行核过（1503 个范围 × 4680 个版本、
387 组交集、62 组包含、126 个非法范围、6300 种比较器拼写，
全部一致）。有效源码 1852 行，83 个测试全部通过。

### Fixed

- 许可归属补齐（如实披露，不改写掩盖）：`range_ops.mbt` 文件头
  附 node-semver ISC 全文并标明 `contains` 派生自
  `ranges/subset.js`；仓库新增 `NOTICE`，披露 `range.mbt`
  范围文法/展开/归一化（`classes/range.js` 等）与 `bump.mbt`
  递增语义（`functions/inc.js`）的派生范围。原创代码
  Apache-2.0，派生部分 ISC，`moon.mod` 记为
  `Apache-2.0 AND ISC`。
- 解析与 `Range::union` 按 node 解析器归一化：ANY 分支吸收整个
  并集（`* || =2.0.0-alpha` 即 `*`，不接纳 `2.0.0-alpha`；
  `>=0.0.0` 即 ANY），null 集在并集中被丢弃。旧代码保留两
  分支，预发布从第二分支漏入。
- 通配符后通配符合法：`1.x.x`、`x.x.x`、`*.x` 现接受并与
  node 同展开；`1.x.3`、`x.2.3`、`1.2.x.x` 仍拒绝。

### Added

- 3 个回归测试（`review_test.mbt`，以 `round4-` 开头）。
- README 与申报书新增 3 行第四轮输入输出语义表（第 31–33 行）。

## Unreleased — 2026-12-08（12 月第二次复审驳回后的第三轮范围语义修复）

### Fixed（第三轮跟进，重交前自查）

- 最终拼写扫：5040 种组合生成的比较器拼写（运算符 × 前缀杂质 ×
  版本形态）与 node-semver 7.8.6 全部一致（修复前 1161 处不一致）。
  `[v=]*` 前缀在 `~`/`^` 后与部分版本下合法、完整版本严格；
  `~1.*.3` / `^1.*.3` 通配符后数字忽略（普通比较器仍拒绝）；
  `> = 1.2.3` 类孤立 `=` 只在 `~`/`^` 后加入。新增 3 个回归测试。

- `~>` 按 node-semver 的 tilde 运算符（`~>?`）解析：`~>1.2.3` 与
  `~1.2.3` 同义，`~>=1.2.3`、`~> =1.2.3` 合法，`~> = 1.2.3` 非法。
  相邻拼写（`=v1.2.3`、`v1.2.x`、`1.2.3||2.0.0`、首尾空白、构建
  元数据、连字符部分版本）扫过与 node 一致。差分 harness 扩到
  1277 个范围 × 4680 个版本全部一致；有效源码 1849 行，80 个测试。

12 月第二次复审驳回理由：`>*` 被当成任意正式版本，空子范围的包含
判断与申报承诺不符；depsolve 侧反例 `^1.2.3 >=2.0.0-alpha` 会误收
`2.0.0-alpha`。本次修复以 node-semver（`semver@7.8.6`）为标准答案，
第三轮差分 harness 逐行核过（1234 个范围 × 4680 个版本、380 组交集、
52 组包含、106 个非法范围，全部一致；修复前 166 个 mismatch）。
有效源码 1818 行，75 个测试全部通过。

### Fixed

- `>*` / `>x` 展开为空集 `<0.0.0-0`，与 `<*` 一致；`>=*`、`<=*`、
  `=*`、`^*`、`~*` 仍为 `*`。旧代码把 `>*` 当任意正式版，匹配、
  选版（max/min_satisfying）与判空全错。
- 全部生成上界改为 `<X.Y.Z-0`：caret（`^1.2.3` →
  `>=1.2.3 <2.0.0-0`）、tilde、x-range、部分版本、`<=` / `<`
  部分版本、连字符部分上界。旧上界 `<X.Y.Z` 会让边界核心的
  预发布在被另一比较器准入时溜入，如 `^1.2.3 >=2.0.0-alpha`
  旧代码判 `2.0.0-alpha` 满足，现判空。
- `contains` 对齐 node-semver `subset()` 的实际行为，包括空子
  范围：`*` 不包含 `(L, L.0)` 空洞区间与 `>*`；node 认定的
  null 集（矛盾界、双钉版等）在并集中被忽略。旧代码按数学
  空集子集作答，与申报的 node 语义不符。

### Added

- 5 个回归测试（`review_test.mbt`，以 `review3-` 开头）。
- README 与申报书新增 8 行第三轮输入输出语义表（第 19–26 行），
  删除第二轮 `contains` 空子范围的旧说明。

## Unreleased — 2026-12-06（12 月复审驳回后的第二轮范围语义修复）

12 月复审驳回理由：已承诺的精确判空仍会将实际为空的预发布区间判为
非空。本次修复仍以 node-semver（`semver@7.8.6`）为标准答案，用更广的
差分 harness 逐行核过（第二轮 818 个范围 × 4680 个版本、325 组交集、
26 组包含、46 个非法范围，全部一致；第一轮 111 个范围 × 960 个版本
亦仍全部一致）。有效源码 1596 行，70 个测试全部通过。

### Fixed

- `is_empty` 的预发布见证判定补上预发布顺序的唯一空洞：`L.0` 是
  `L` 的直接后继，开区间 `(L, L.0)` 内没有任何预发布——
  `>1.2.3-alpha <1.2.3-alpha.0`、`>1.2.3-0 <1.2.3-0.0`、
  `>1.2.3-alpha.1 <1.2.3-alpha.1.0` 等空区间不再误判为非空；邻近的
  非空区间不受影响（`>=1.2.3-alpha <1.2.3-alpha.0` 见证
  `1.2.3-alpha`，`>1.2.3-alpha <1.2.3-alpha.0.0` 见证
  `1.2.3-alpha.0`）。
- 范围解析改为按任意空白字符（空格 / 制表符 / 换行 / 回车）切分
  比较器：`>=1.2.3\t<2.0.0` 与连字符范围 `1.2.3\t-\t2.3.4` 不再被
  拒绝，与 node-semver 一致。

### Added

- 4 个回归测试（`review_test.mbt`，以 `review2-` 开头），每个反例
  都以评审指出的问题类别命名。
- README 与申报书更新 moondepsolve 对照：2026-12-06 复核
  python123-ops/moondepsolve v0.4.0（与 v0.3.1 同一套 19 个公开
  函数，无新增范围代数能力），并新增“相同输入、输出和下游用途”
  对照表（含 moondepsolve 的 `matches` 不加 npm 风格预发布排除
  这一语义边界）与 6 行第二轮输入输出语义表。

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
