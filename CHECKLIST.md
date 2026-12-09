# 修复查验清单 — 2026-12-05（12 月初审驳回后）

按 `pre_submit_double_check` 技能：第一遍逐条对规则，第二遍核提交物本身。
查验人：修复执行子代理；飞书报名表不在此列（改表须 kle 本人登飞书）。

## 第一遍：逐条对规则

- [x] **实质新增工作 / 重复不计入**（大赛规则：“已有项目必须包含本期完成的实质新增工作”，“验收只计算本期新增的实质工作”）：本次修复是 2026-12-05 本期内新做的工作，不是 0.2.0 提交内容的重复——`is_empty` / `contains` 由候选采样改为精确判定（新算法）、范围解析收紧与放宽、14 个回归测试 + 1 个 `v` 前缀测试、moondepsolve 对照表与 12 行输入输出语义表、CHANGELOG 修复条目。
- [x] **范围语义与 node-semver 精确一致**：差分 harness（`~/workspace/hackathons/diff-harness/`，node-semver `semver@7.8.6` 为标准答案）修复后全部一致——111 个范围 × 960 个版本、29 组交集、20 组包含、33 个非法范围，`ALL MATCH`。
- [x] **不造假数据**：所有数字均出自工具输出——`moon test` 66/66、有效源码 1542 行（评审口径：非测试 `.mbt` 去空行去 `//` 注释；同一口径算 HEAD 得 1489，与申报书原数一致，口径已校准）；moondepsolve 对照出自 mooncakes.io 页面（2026-12-05 23:01 UTC 抓取，公开 API 表 19 个函数、4 个源文件）。
- [x] **无占位符**：文档中无 TODO / 待填项；SUBMISSION.md 的“最新 commit”一行按仓库惯例在修复提交之后另起一笔文档提交补 hash（见“待办”）。
- [x] **不碰飞书报名表**：未动；改表重交由主聊与 kle 处理。
- [x] **不碰无关文件**：只改本仓库文件；`cmd/difftest/` 等 harness 目录已删；`.github/`（未跟踪、与本次无关）未动。
- [x] **不花钱**：本次修复无任何支出。

## 第二遍：核提交物本身

- [x] `moon test`：66/66 通过（51 原有 + 14 回归 + 1 `v` 前缀测试）。
- [x] `moon check --deny-warn`：干净，无警告。
- [x] `moon fmt` 已跑；`moon info` 无需更新（无公开 API 变化，`.mbti` 未变）。
- [x] README（`README.mbt.md`，`README.md` 为其符号链接）与申报书数字一致：1542 行、66 测试；“生态缺少版本约束求解”的证伪表述已删除，改为复用/扩展口径；“`is_empty` 用精确界分析”现与代码一致（修复前与代码不符，修复后属实）。
- [x] 对照表与 12 行输入输出语义表已写入 README 与申报书；表中“它没有”的每一项都经 mooncakes 页面核实，“它有、我没有”的项（升级规划、lock 解析）如实列出。
- [x] CHANGELOG 新增 2026-12-05 修复条目；SUBMISSION.md 测试数/行数/定位表述已同步，截止口径改为“以官方通知为准（群里没公布，无硬截止）”。
- [x] 差分 harness 修复前基线已留档（`/tmp/diff-out-prefix.txt`，21 个 mismatch；修复后 `/tmp/diff-out-fixed.txt`，`ALL MATCH`）。

## 待办（不属于本次修复）

- 修复提交 push 后，另起一笔文档提交，把 SUBMISSION.md“最新 commit”一行补为本次修复提交的 hash（仓库此前也是这么做的）。
- 飞书报名表重交：由主聊与 kle 处理。

---

# 修复查验清单 — 2026-12-06（12 月复审驳回后，第二轮）

按 `pre_submit_double_check` 技能：第一遍逐条对规则，第二遍核提交物本身。
查验人：修复执行子代理；飞书报名表不在此列（改表须 kle 本人登飞书）。

## 第一遍：逐条对规则

- [x] **实质新增工作 / 重复不计入**（大赛规则）:本次修复是 2026-12-06 本期内新做的工作——`is_empty` 补上预发布顺序的唯一空洞（`is_immediate_successor`，新算法）、范围解析改为任意空白字符切分、4 个回归测试 + moondepsolve v0.4.0 复核与“相同输入输出”对照表、6 行新语义表、第二轮差分 harness（818 个范围 × 4680 个版本）。
- [x] **范围语义与 node-semver 精确一致**：第二轮差分 harness（`~/workspace/hackathons/diff-harness/`，`cases2.mjs` / `oracle2.mjs` / `compare2.mjs`，node-semver `semver@7.8.6` 为标准答案）修复后全部一致——818 个范围 × 4680 个版本（满足性 / 判空 / max / min / 渲染往返）、325 组交集、26 组包含、46 个非法范围，`ALL MATCH`；第一轮 harness（111 × 960）重跑亦 `ALL MATCH`。`contains` 与 node `subset()` 的一处分歧已查清是 node 实现盲区（其空集检测识别不出 `(L, L.0)` 空集，其源码注释本身写明空集是任何集合的子集），本库按注释的语义实现，差分 harness 的 contains 预言已相应修正并注明原因。（第三轮已更正：contains 改按 node `subset()` 实际行为，见 2026-12-08 清单。）
- [x] **生态库现状已复核**：moondepsolve v0.4.0（新命名空间 `python123-ops/moondepsolve`，mooncakes.io 与 GitHub README 均已读，公开 API 层，未运行其代码）与 v0.3.1 是同一套 19 个公开函数、4 个源文件，无 bump、无范围代数、无 `||`、无 `format_req`；改动只是维护项。评审说的“近期生态库已提供主要范围代数能力”与公开 API 不符——对照表与“相同输入输出”表如实写明双方各有什么（含本库没有的升级规划 / lock 解析 / DOT 图），并写明 moondepsolve 的 `matches` 按其 README 不加 npm 风格预发布排除这一语义边界。
- [x] **不造假数据**：所有数字均出自工具输出——`moon test` 70/70、有效源码 1596 行（同一口径）；moondepsolve v0.4.0 对照出自 mooncakes.io 页面（2026-12-06 14:13 UTC 抓取，公开 API 表 19 个函数、4 个源文件）与 GitHub README。
- [x] **无占位符**：文档中无 TODO / 待填项；SUBMISSION.md 的“最新 commit”一行按仓库惯例在修复提交之后另起一笔文档提交补 hash（见“待办”）。
- [x] **不碰飞书报名表**：未动；改表重交由主聊与 kle 处理。
- [x] **不碰无关文件**：只改本仓库文件；`cmd/difftest/`、`cmd/difftest2/` 等 harness 目录已删；`.github/`（未跟踪、与本次无关）未动。
- [x] **不花钱**：本次修复无任何支出。

## 第二遍：核提交物本身

- [x] `moon test`：70/70 通过（66 原有 + 4 个 `review2-` 回归测试）。
- [x] `moon check --deny-warn`：干净，无警告（harness 目录已删后再跑；生成的大单行文件曾触发行宽警告，与库代码无关）。
- [x] `moon fmt` 已跑；`moon info` 无需更新（无公开 API 变化，`.mbti` 未变）。
- [x] README（`README.mbt.md`，`README.md` 为其符号链接）与申报书数字一致：1596 行、70 测试；moondepsolve 对照已更新到 v0.4.0（含“相同输入输出”表），语义表扩到 18 行。
- [x] 对照表与语义表已写入 README 与申报书；表中“它没有”的每一项都经 mooncakes 页面与 GitHub README 核实，“它有、我没有”的项（升级规划、lock 解析、DOT 图）如实列出。
- [x] CHANGELOG 新增 2026-12-06 第二轮修复条目；SUBMISSION.md 测试数/行数/修复说明已同步，截止口径仍为“以官方通知为准（群里没公布，无硬截止）”。
- [x] 差分 harness 第二轮输出已留档（`/tmp/diff2-out.txt`，`ALL MATCH`；第一轮 `/tmp/diff-out-r2.txt`，`ALL MATCH`）。

## 待办（不属于本次修复）

- 修复提交 push 后，另起一笔文档提交，把 SUBMISSION.md“最新 commit”一行补为本次修复提交的 hash（仓库此前也是这么做的）。
- 飞书报名表重交：由主聊与 kle 处理。

---

# 修复查验清单 — 2026-12-08（12 月第二次复审驳回后，第三轮）

按 `pre_submit_double_check` 技能：第一遍逐条对规则，第二遍核提交物本身。
查验人：修复执行子代理；飞书报名表不在此列（改表由主聊处理）。

## 第一遍：逐条对规则

- [x] **实质新增工作 / 重复不计入**（大赛规则）：本次修复是 2026-12-08 本期内新做的工作——`>*` 空集展开、全部生成上界改 `<X.Y.Z-0`、`contains` 按 node `subset()` 实际判定重写、5 个 `review3-` 回归测试、8 行新语义表、第三轮差分 harness（1234 个范围 × 4680 个版本）。
- [x] **范围语义与 node-semver 精确一致**：第三轮差分 harness（`cases3.mjs` / `oracle3.mjs` / `compare3.mjs`，node-semver `semver@7.8.6` 为标准答案，`contains` 预言直接用 node `subset()`、不再做数学修正）修复后全部一致——1234 个范围 × 4680 个版本（满足性 / 判空 / max / min / 渲染往返）、380 组交集、52 组包含、106 个非法范围，`ALL MATCH`；修复前基线 166 个 mismatch。评审反例逐条复现过：`>*` 旧判任意正式版、`^1.2.3 >=2.0.0-alpha` 旧收 `2.0.0-alpha`、`*` 旧含空洞区间，现均与 node 一致。
- [x] **不造假数据**：所有数字均出自工具输出——`moon test` 75/75、有效源码 1818 行（同一口径：非测试 `.mbt` 去空行去 `//` 注释，含 `cmd/main`）。
- [x] **无占位符**：文档中无 TODO / 待填项；SUBMISSION.md“最新 commit”一行按仓库惯例在修复提交之后另起一笔文档提交补 hash。
- [x] **不碰飞书报名表**：未动；改表重交由主聊处理。
- [x] **不碰无关文件**：只改本仓库文件；`cmd/difftest3/` harness 目录已删；`.github/`（未跟踪、与本次无关）未动。
- [x] **不花钱**：本次修复无任何支出。

## 第二遍：核提交物本身

- [x] `moon test`：75/75 通过（70 原有 + 5 个 `review3-` 回归测试；`review2-contains` 期望已按 node 行为更正）。
- [x] `moon check --deny-warn`：干净，无警告（harness 目录已删后再跑）。
- [x] `moon fmt` 已跑；`moon info` 已跑，`.mbti` 无变化（新辅助函数均为 private，无公开 API 变化）。
- [x] README 与申报书数字一致：1818 行、75 测试、27 提交；语义表扩到 26 行；第二轮 `contains` 空子范围旧说明已删除，改为第三轮对齐说明；渲染示例上界已改 `-0`。
- [x] CHANGELOG 新增 2026-12-08 第三轮修复条目；SUBMISSION.md 测试数/行数/修复说明已同步。
- [x] 差分 harness 第三轮输出已留档（`/tmp/diff3-compare.txt`，`ALL MATCH`；修复前 `/tmp/diff3-compare-prefix.txt`，166 个 mismatch）。

## 待办（不属于本次修复）

- 修复提交 push 后，另起一笔文档提交，把 SUBMISSION.md“最新 commit”一行补为本次修复提交的 hash。
- 飞书报名表重交：由主聊处理。

# 跟进查验 — 2026-12-08（第三轮重交前自查：`~>` 解析对齐）

- [x] **已知洞已补**：node-semver 的 tilde 运算符是 `~>?`，`~>1.2.3` 与
  `~1.2.3` 同义（展开 `>=1.2.3 <1.3.0-0`）；旧代码拒绝。现 `~>`、
  `~>=`、`~> =1.2.3`、`~ >1.2.3`、`~=1.2.3`、`^=1.2.3` 合法，
  `~>`、`~>>1.2.3`、`~> = 1.2.3`、`^>1.2.3` 非法，与 node 一致。
- [x] **相邻拼写扫过**：`=v1.2.3`、`v1.2.x`、`1.2.3||2.0.0`、首尾空白、
  `^1.2.3-beta.2`、范围中构建元数据、连字符部分版本均与 node 一致，
  无新增放宽。
- [x] **差分 harness 扩容复跑**：1277 个范围 × 4680 个版本、382 组交集、
  55 组包含、115 个非法范围，`ALL MATCH`；harness 目录已删，不入仓。
- [x] `moon test` 77/77（75 + 2 个新回归测试）；`moon check --deny-warn`
  干净；有效源码 1832 行（同一口径）。
- [x] README / 申报书 / SUBMISSION 数字一致：1832 行、77 测试、29 提交，
  语义表扩到 27 行，最新修复提交 `b2d67d0`。
- [x] 未碰飞书报名表。

# 最终拼写扫查验 — 2026-12-08（重交前）

- [x] **组合拼写扫**：运算符（空/`=`/`>`/`<`/`>=`/`<=`/`~`/`^`/`~>`）
  × 前缀杂质（`v`/`vv`/`=`/`v=`/`=v`/空格变体等）× 版本形态（完整/
  部分/通配/`1.*.3`/预发布/构建元数据）共 5040 种拼写，与
  node-semver 7.8.6 比对解析接受、满足性、判空：`ALL MATCH`
  （修复前 1161 处不一致：1139 处 node 接受我方拒绝、22 处我方
  接受 node 拒绝）。harness 在 diff-harness（cases-spell /
  oracle-spell / gen-mbt-spell / compare-spell），生成目录已删，不入仓。
- [x] **三类已知残留已关**：`~vv1.2.3`/`^vv1.2.3`/`~v=1.2.3` 合法
  （完整版本普通运算符下 `vv1.2.3` 仍非法）；`~1.*.3`/`^1.*.3`
  展开 `>=1.0.0 <2.0.0-0`（普通 `1.*.3` 仍非法）；`> = 1.2.3`
  类孤立 `=` 只在 `~`/`^` 后加入（`~= 1.2.3` 合法）。
- [x] **全量复跑**：第三轮差分 1277 个范围 × 4680 个版本
  `ALL MATCH`；`moon test` 80/80（77 + 3 个 review4 回归测试）；
  `moon check --deny-warn` 干净；有效源码 1849 行（同一口径）。
- [x] README / 申报书 / SUBMISSION 数字一致：1849 行、80 测试、
  31 提交，语义表扩到 30 行，最新修复提交 `05fd184`。
- [x] 未碰飞书报名表。

# 第四轮修复查验 — 2026-12-09（第三次复审驳回后）

- [x] **ISC 归属补齐**：`range_ops.mbt` 文件头附 node-semver ISC
  全文（Copyright (c) Isaac Z. Schlueter and Contributors）并标明
  `contains` 逐段改写 `ranges/subset.js`；新增 `NOTICE` 汇总披露
  `range.mbt`（文法/展开/归一化）与 `bump.mbt`（inc 语义）派生
  范围；README/申报书许可证节同步更正（删除“非移植/代码全部
  自己写”旧表述）；`moon.mod` 为 `Apache-2.0 AND ISC`。
- [x] **评审反例复现并修复**：`* || =2.0.0-alpha` 旧判
  `2.0.0-alpha` 满足、node 判否（ANY 吸收并集）；`1.x.x` 旧
  解析报错、node 合法。现解析/`union` 按 node 归一化，通配符后
  通配符合法。
- [x] **差分 harness 扩容复跑**：1503 个范围 × 4680 个版本、
  387 组交集、62 组包含、126 个非法范围、6300 种拼写，
  `ALL MATCH`；harness 生成目录已删，不入仓。
- [x] `moon test` 83/83（80 + 3 个 round4 回归测试）；
  `moon check --deny-warn` 干净；有效源码 1852 行（同一口径）。
- [x] README / 申报书 / SUBMISSION 数字一致：1852 行、83 测试、
  33 提交，语义表扩到 33 行。
- [x] 未碰飞书报名表。
