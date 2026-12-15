# suncoke/semver

一个严格遵循 [Semantic Versioning 2.0.0](https://semver.org/) 规范的 MoonBit
语义化版本库：版本解析、优先级比较，以及 node-semver 风格的版本范围
（`^`、`~`、连字符范围、通配符、`||` 并集）与满足性检查。零依赖，仅使用
MoonBit 核心库。

> 本项目为 **2026 MoonBit 国产基础软件生态开源大赛 · 11 月黑客松**（新项目方向）
> 参赛作品，12 月赛季继续申报（0.2.0）。11 月主题是「让 AI 写得更顺畅，
> 也让软件经得起检验」——本库的每一处规范细节都有对应测试用例，
> 包括 semver.org 第 11 条的官方排序链和 node-semver 的预发布准入规则。

## 功能

- **严格解析**：`major.minor.patch[-prerelease][+build]`，按规范拒绝前导零、
  空标识符、非法字符，并给出可读的错误信息。版本语法另与 node-semver
  一致：接受一个前导小写 `v`（`v1.2.3`），拒绝 `V` 与 `vv`。
- **规范优先级**：实现 SemVer 2.0.0 第 11 条完整规则——数字标识符按数值比较
  （超长数字串也不会溢出）、数字标识符低于字母标识符、构建元数据不参与比较。
- **版本范围**：精确版本、`>`/`>=`/`<`/`<=`、部分版本（`1.2`、`1`）、
  通配符（`1.2.x`、`*`）、`^` 与 `~` 范围、连字符范围（`1.2.3 - 2.3.4`）、
  空格连接的 AND 集合、`||` 并集。
- **预发布准入规则**：与 node-semver 一致——预发布版本仅当某个比较器以相同
  `major.minor.patch` 命名了预发布时才会被范围接纳。
- **max_satisfying / min_satisfying**：从候选版本中选出满足范围的最高 / 最低版本（包管理器解析核心操作）。
- **范围代数**：`Range::intersect`（交集）、`Range::union`（并集）、
  `Range::is_empty`（是否不匹配任何版本）、`Range::contains`（包含判断）。
  `is_empty` 是精确判定：区间分析加预发布准入分析，不靠候选采样——
  例如 `<1.2.3` 判为非空（见证 `0.0.0`），`>1.2.3-alpha <1.2.3-alpha.1`
  判为非空（见证 `1.2.3-alpha.0`），`>1.2.3 <1.2.4` 判为空。
  交集会保持预发布准入规则——只有双方都接纳的预发布才会被接纳，
  例如 `>=1.2.3-alpha` 与 `>=1.0.0` 的交集是 `>=1.2.3`，而不是错误地
  继续接纳 `1.2.3-beta`。
- **版本递增**：与 node-semver 7.8.6 `inc()` 完全一致的
  `bump_major` / `bump_minor` / `bump_patch` / `bump_prerelease` /
  `next_prerelease(tag)`，以及带校验的构造 `with_prerelease` /
  `with_build` / `Version::from_parts`。预发布版本递增时：patch 直接
  去掉后缀（`1.2.3-rc.1` → `1.2.3`）、minor 在 `x.y.0-<pre>` 与 major
  在 `x.0.0-<pre>` 同样只去后缀；无数字标识符时追加 `.0`
  （`1.2.3-alpha` → `1.2.3-alpha.0`），有数字时递增最靠右的那个
  （`1.2.3-alpha.1.beta` → `1.2.3-alpha.2.beta`）。`bump_build` 是本库
  新增的标注递增（非 node `inc` 语义）。数字标识按字符串递增，
  超长数字也不会溢出。
- **比较补全**：`eq` / `ne` / `le` / `ge`、`compare_to`、`is_stable`、
  按优先级排序的 `Version::sort`。
- **规范化渲染**：`Range::to_string` 把解析后的范围渲染回标准形式
  （如 `^1.2.0` → `>=1.2.0 <2.0.0-0`），渲染结果可重新解析为等价范围。
- **可读的错误信息**：解析失败时错误信息会引用原始输入，例如
  `invalid minor version '02' in version '1.02.3'`。

## 快速上手

在你的 MoonBit 项目中添加依赖（发布到 mooncakes 后）：

    moon add suncoke/semver

使用示例：

    import {
      "suncoke/semver" @semver,
    }

    let v = @semver.parse("1.2.3-rc.1")        // Result[Version, String]
    let ok = @semver.check("1.4.2", "^1.2.0")  // Ok(true)
    let no = @semver.check("2.0.0", "^1.2.0")  // Ok(false)

运行本仓库自带的演示：

    moon run cmd/main

输出节选：

    == parse & precedence ==
    1.0.0-beta.11 < 1.0.0-rc.1 : true
    1.0.0-rc.1 < 1.0.0 : true
    == range checks ==
    1.4.2 satisfies '^1.2.0': true
    1.2.3-beta satisfies '>=1.2.3-alpha': true
    == max satisfying ^1.0.0 ==
    best match: 1.4.0
    == bump ==
    1.2.3 bump minor: 1.3.0
    1.2.3-rc.1 bump prerelease: 1.2.3-rc.2
    1.2.3-beta.1 next rc: 1.2.3-rc.0
    == range algebra ==
    intersect: >=1.2.3 <2.0.0
    disjoint intersect is_empty: true
    union: >=1.0.0 <2.0.0-0 || >=2.0.0 <3.0.0-0

演示还支持子命令（`--` 之后的参数会被原样传给程序）：

    moon run cmd/main -- bump 1.2.3 minor            # 1.3.0
    moon run cmd/main -- bump 1.2.3-rc.1 prerelease rc # 1.2.3-rc.2
    moon run cmd/main -- satisfies 1.4.2 "^1.2.0"     # true
    moon run cmd/main -- range "^1.2.0" intersect ">=1.5.0 <2.0.0"
    moon run cmd/main -- range "^1.0.0" union "^2.0.0"
    moon run cmd/main -- range "^1.0.0" empty
    moon run cmd/main -- range ">=1.0.0 <2.0.0" contains "^1.2.0"

## API 概览

| API | 说明 |
| --- | --- |
| `parse(String) -> Result[Version, String]` | 严格解析版本字符串 |
| `Version::new(Int, Int, Int) -> Version` | 构造正式版本 |
| `Version::to_string() -> String` | 规范字符串形式 |
| `Version::is_prerelease() -> Bool` | 是否带预发布后缀 |
| `compare(Version, Version) -> Int` | 按 SemVer 优先级比较 |
| `Version::lt / gt / eq / ne / le / ge` | 小于 / 大于 / 等于 / 不等 / 小于等于 / 大于等于（按优先级） |
| `Version::compare_to` | 链式比较，返回负数 / 零 / 正数 |
| `Version::is_stable()` | 是否正式版（无预发布后缀） |
| `Version::from_parts(...) -> Result[Version, String]` | 带校验的分量构造 |
| `Version::sort(Array[Version]) -> Array[Version]` | 按优先级升序排序 |
| `Version::bump_major / bump_minor / bump_patch` | 递增并清掉后缀 |
| `Version::bump_prerelease()` | npm 风格的预发布递增 |
| `Version::next_prerelease(tag)` | 带标签的预发布递增 |
| `Version::bump_build()` | 构建元数据递增（本库标注，非 node `inc`） |
| `Version::with_prerelease / with_build` | 带校验的后缀替换 |
| `Version::clear_prerelease / clear_build` | 清掉预发布 / 构建元数据 |
| `Range::intersect / union` | 范围交集 / 并集 |
| `Range::is_empty()` | 是否不匹配任何版本 |
| `Range::contains(Range) -> Bool` | 是否包含另一范围 |
| `min_satisfying(Array[Version], Range) -> Version?` | 满足范围的最低版本 |
| `Range::parse(String) -> Result[Range, String]` | 解析范围字符串 |
| `Range::satisfies(Version) -> Bool` | 版本是否满足范围 |
| `check(String, String) -> Result[Bool, String]` | 一步到位的字符串版检查 |
| `max_satisfying(Array[Version], Range) -> Version?` | 满足范围的最高版本 |
| `Range::to_string() -> String` | 把范围渲染回标准形式 |

## 与生态现有库的关系（moondepsolve 对照）

12 月初审指出“近期维护的生态库已覆盖其核心范围能力”，即
[python123/moondepsolve v0.3.1](https://mooncakes.io/docs/python123/moondepsolve@0.3.1)。
2026-12-06 复核发现该库已出维护版
[python123-ops/moondepsolve v0.4.0](https://mooncakes.io/docs/python123-ops/moondepsolve@0.4.0)
（新命名空间，旧包保留）。逐项核实 v0.4.0 的公开 API 表与 4 个源文件
（`moondepsolve.mbt`、`conflict_report.mbt`、`dependency_graph.mbt`、
`upgrade_plan.mbt`）后确认：**v0.4.0 与 v0.3.1 是同一套 19 个公开函数，
没有新增范围代数能力**——改动只是维护项（MoonBit 0.10.19 适配、数值
溢出 / 前导零 / 畸形预发布标识符修复、范围边界溢出检查）。对照如下——
只写核实过的差异：

| 能力 | python123/moondepsolve v0.3.1 与 python123-ops/moondepsolve v0.4.0（公开 API 相同） | suncoke/semver 0.2.0 |
| --- | --- | --- |
| 版本解析 / 比较 | `parse_version` / `format_version` / `compare_version` | `parse` / `compare` / `to_string`，另有 `eq` / `ne` / `le` / `ge` / `compare_to` / `is_stable` / `sort` |
| 范围解析 / 匹配 | `parse_req` / `matches`；`VersionReq` 只有一组 `comparators`，无 `||` 并集结构 | `Range::parse` / `satisfies`，支持 `||` 并集 |
| 预发布准入规则 | `matches` 按比较器直接匹配，**不加 npm 风格预发布排除**（其 README 原文）；不支持 `||`、连字符范围、裸 `*` | `satisfies` 严格执行 node-semver 准入规则：预发布版本只在某比较器点名同一 `major.minor.patch` 的预发布时才被接纳 |
| 版本递增 bump | 无（19 个公开函数与 4 个源文件里都没有） | 有：`bump_major` / `bump_minor` / `bump_patch` / `bump_prerelease` / `next_prerelease` / `bump_build` / `with_prerelease` / `with_build` |
| 范围代数 | 无（无 `intersect` / `union` / `is_empty` / `contains` / `min_satisfying` / `max_satisfying`） | 有：`intersect` / `union` / `is_empty` / `contains` / `min_satisfying` / `max_satisfying` |
| 范围渲染往返 | 无 `format_req`（只有 `format_version`） | `Range::to_string`，渲染后重解析，满足性不变 |
| 判空 `is_empty` | 无该公开函数 | 有：区间 + 预发布准入精确判定 |
| 依赖求解 | 有 `resolve`，另有升级规划 `plan_upgrade`、冲突报告、依赖图（文本 / DOT）、lock 解析 | 无求解器——本库是范围层；求解由姊妹项目 `suncoke/depsolve` 提供，它以本库为范围引擎 |
| CLI | `cmd/cli`：`resolve` / `plan`（读 registry / lock 文件） | `cmd/main`：`bump` / `satisfies` / `range`（`intersect` / `union` / `empty` / `contains`）演示子命令 |
| 验证方式 | CI（测试 / 格式化 / CLI 回归） | 与 node-semver（`semver@7.8.6`）差分测试：1503 个范围 × 4680 个版本，全部一致 |

12 月复审要求“结合相同输入、输出和下游用途说明与现有库的关系”。
下表用**同一输入**对比两库的输出（moondepsolve 一栏按其 README
原文与公开 API 表推断，未运行其代码）：

| 相同输入 | moondepsolve v0.4.0 | suncoke/semver 0.2.0 | 下游用途的差别 |
| --- | --- | --- | --- |
| `matches` / `satisfies(1.5.0-beta, ">=1.0.0 <2.0.0")` | 真：比较器数值上都通过，不排除预发布 | 假：无比较器点名 `1.5.0` 的预发布 | 用它做求解会锁入 npm 认为不合规的预发布；本库 + depsolve 在此输入上报冲突 |
| 范围 `^1.0.0 \|\| ^2.0.0` | 不支持 `||`（`VersionReq` 只有一组 comparators） | 解析为并集，`satisfies(2.5.0)` 为真 | “任一主版本都行”的约束只能用本库表达 |
| 范围 `1.2.3 - 2.3.4` | 不支持连字符范围 | `>=1.2.3 <=2.3.4` | 同上 |
| `is_empty(">1.2.3-alpha <1.2.3-alpha.0")` | 无该函数，无法回答 | 真（空） | 无法判断一个组合约束是否无解；本库可判定 |
| `bump_minor(1.2.3)` | 无该函数 | `1.3.0` | 发布流程的版本递增需另写 |
| 升级规划 / lock 解析 / DOT 依赖图 | 有 `plan_upgrade` / `parse_lock` / `format_graph_dot` | 无 | 这三项是 moondepsolve 的增量，本库没有——上表如实列出，不虚报 |

定位：本库不是 moondepsolve 的重复，而是**复用关系之外的范围层扩展**——
moondepsolve 是“解析器优先”的库（范围处理是为求解服务的手段），本库是
独立的范围库（bump、范围代数、并集范围、渲染往返、精确判空、严格的
node-semver 预发布准入），姊妹项目 `suncoke/depsolve` 直接复用本库做它
的范围引擎。moondepsolve 有的升级规划与 lock 解析，本库没有。

## 范围语义：具体输入输出（与 node-semver 差分验证）

12 月初审要求“用具体输入输出界定实际可用的范围语义”。下表每一行都
以 node-semver（`semver@7.8.6`）为标准答案，用差分 harness
（`~/workspace/hackathons/diff-harness/`，第四轮 1503 个范围 × 4680 个版本、
387 组交集、62 组包含、126 个非法范围；前三轮用例是其子集）逐行核过；
“本库结果”为修复后的实测：

| # | 输入 | 按 node-semver 语义应有的结果 | 本库结果（修复后） | 说明 |
| --- | --- | --- | --- | --- |
| 1 | 范围 `<1.2.3`，判空 | 非空，见证 `0.0.0` | 非空 | 旧代码误判为空（候选采样漏了比比较器版本更小的见证） |
| 2 | 范围 `>1.2.3-alpha <1.2.3-alpha.1`，判空 | 非空，见证 `1.2.3-alpha.0` | 非空 | 评审指出的预发布漏判 |
| 3 | 范围 `>1.2.3 <1.2.4`，判空 | 空 | 空 | 其间只有不被接纳的预发布 |
| 4 | `*` 包含 `1.2.3-alpha`？ | 否 | 否 | 旧代码误判为是 |
| 5 | `1.2.3-alpha` 满足 `1.2.x-alpha`？ | 否（只接纳正式版） | 否 | 预发布后缀只影响部分版本的下界 |
| 6 | `1.2.0` 满足 `1.2.x-alpha`？ | 是 | 是 | |
| 7 | 约束 `1.*.3` | 非法，无解 | 解析错误 | 旧代码当成 `>=1.0.0 <2.0.0`，求解器会锁 `1.5.0` |
| 8 | 约束 `1.x-alpha` / `x-alpha` | 非法，无解 | 解析错误 | 旧代码当成 `*`，求解器会锁任意版本 |
| 9 | 约束 `1.2.3+build..x` / `1.2.3+` | 非法 | 解析错误 | 空构建标识符 |
| 10 | `v1.2.3` / `>= 1.2.3` | 合法（`=1.2.3` / `>=1.2.3`） | 合法 | 旧代码拒绝 |
| 11 | `^1.2.3` 与 `>=1.5.0 <2.0.0` 的交集 | 同时满足两侧的版本即 `>=1.5.0 <2.0.0` | `>=1.5.0 <2.0.0` | 交集规范化渲染 |
| 12 | `=1.2.3-alpha` 与 `^1.0.0` 的交集 | 空（无版本同时满足两侧） | 空，渲染为 `<0.0.0-0` | 钉住预发布与正式版范围求交为空 |
| 13 | 范围 `>1.2.3-alpha <1.2.3-alpha.0`，判空 | 空 | 空 | **第二轮修复**：旧代码误判为非空——预发布顺序不稠密，`L.0` 是 `L` 的直接后继，开区间 `(L, L.0)` 内没有任何预发布 |
| 14 | 范围 `>1.2.3-0 <1.2.3-0.0`，判空 | 空 | 空 | 同上，数字标识符情形 |
| 15 | 范围 `>1.2.3-alpha <1.2.3-alpha.0.0`，判空 | 非空，见证 `1.2.3-alpha.0` | 非空 | `(L, L.0)` 是唯一的空洞：多一位标识符，`L.0` 本身就落在区间内 |
| 16 | 范围 `>=1.2.3-alpha <1.2.3-alpha.0`，判空 | 非空，见证 `1.2.3-alpha` | 非空 | 下界含端点时端点本身就是见证 |
| 17 | 约束 `>=1.2.3\t<2.0.0`（制表符分隔） | 合法（`>=1.2.3 <2.0.0`） | 合法 | **第二轮修复**：旧代码只按空格切分，拒绝制表符分隔的比较器 |
| 18 | 约束 `1.2.3\t-\t2.3.4`（制表符分隔的连字符范围） | 合法（`>=1.2.3 <=2.3.4`） | 合法 | 同上 |
| 19 | 范围 `>*` / `<*` / `>x`，判空与匹配 | 空，`1.2.3` 不满足 | 空 | **第三轮修复**：旧代码把 `>*` 当任意正式版；node 把 `>*`、`<*` 都展开为 `<0.0.0-0` |
| 20 | 范围 `>=*` / `<=*` / `=*` | 等于 `*`：`1.2.3` 满足、`1.2.3-alpha` 不满足 | 同左 | 运算符通配符只有 `>`、`<` 为空 |
| 21 | 组合约束 `^1.2.3 >=2.0.0-alpha`，判空 | 空，`2.0.0-alpha` 不满足 | 空 | **第三轮修复**：`^1.2.3` 展开为 `>=1.2.3 <2.0.0-0`，旧上界 `<2.0.0` 让边界预发布溜入 |
| 22 | 组合约束 `~1.2.3 >=1.3.0-alpha` / `1.2.x >=1.3.0-alpha` | 空 | 空 | tilde 与 x-range 的生成上界同为 `<1.3.0-0` |
| 23 | `1.2.3 - 2.3` 与 `>=2.4.0-alpha` 求交 | 空（连字符部分上界 `<2.4.0-0`） | 空 | 部分版本、通配符、`<=` / `<` 部分版本的上界同样带 `-0` |
| 24 | `*` 包含 `>1.2.3-alpha <1.2.3-alpha.0`？ | 否（node `subset()` 实际行为） | 否 | **第三轮修复**：旧代码按数学空集子集返回是；现与 node `subset()` 对齐 |
| 25 | `*` 包含 `>*`？`>*` 包含 `<*`？ | 否；是 | 否；是 | `<0.0.0-0` 本身不被 `*` 包含，两个空运算符通配符互含 |
| 26 | `^1.2.3` 包含 `>* \|\| ^1.2.3`？包含空洞区间 `\|\| ^1.2.3`？ | 是；否 | 是；否 | node 认定的 null 集在并集中被忽略，`(L, L.0)` 空洞不被忽略 |
| 27 | `~>1.2.3` / `~>1.2` / `~>*` | `>=1.2.3 <1.3.0-0` / `>=1.2.0 <1.3.0-0` / `*` | 同左 | node 的 tilde 运算符是 `~>?`；旧代码拒绝 `~>` 拼写，现与 `~` 同义，`~>=1.2.3`、`~> =1.2.3` 亦合法，`~> = 1.2.3` 非法 |
| 28 | `~vv1.2.3` / `^v=1.2.3` / `vv1.2` / `>=vv1.2` | `>=1.2.3 <1.3.0-0` / `>=1.2.3 <2.0.0-0` / `>=1.2.0 <1.3.0-0` / `>=1.2.0` | 同左 | **最终拼写扫**：`[v=]*` 前缀在 `~`/`^` 后与部分版本下合法；完整版本在普通/`>`/`<` 类运算符下严格（`vv1.2.3`、`v=1.2.3` 非法） |
| 29 | `~1.*.3` / `^1.*.3` / `1.*.3 - 2.3` | `>=1.0.0 <2.0.0-0` / 同左 / `>=1.0.0 <2.4.0-0` | 同左 | 通配符后数字在 `~`/`^`/连字符下被忽略；普通比较器 `1.*.3`、`>1.*.3` 仍非法（第 7 行） |
| 30 | `> = 1.2.3` / `~ = 1.2.3` / `~= 1.2.3` | 非法 / `>=1.2.3 <1.3.0-0` / 同左 | 同左 | 孤立的 `=` 只在 `~`、`^` 后加入；`> =1.2.3`（无空格）是 `>=1.2.3`，合法 |
| 31 | `2.0.0-alpha` 满足 `* \|\| =2.0.0-alpha`？ | 否（node 解析为 `*`） | 否 | **第四轮修复**：ANY 分支吸收整个并集，旧代码保留两分支、预发布从第二分支漏入；`>=0.0.0 \|\| =2.0.0-alpha`、`x \|\| =2.0.0-alpha` 同理 |
| 32 | `2.0.0-alpha` 满足 `^1.0.0 \|\| =2.0.0-alpha`？满足 `>=1.0.0 \|\| =2.0.0-alpha`？ | 是；是 | 是；是 | 无 ANY 分支时各分支独立准入预发布；`2.0.0-alpha.1` 两者都不满足 |
| 33 | 约束 `1.x.x` / `x.x.x` / `*.x` | 合法（`>=1.0.0 <2.0.0-0` / `*` / `*`） | 合法 | **第四轮修复**：通配符后通配符合法，旧代码拒绝；`1.x.3`、`x.2.3`、`1.2.x.x` 仍非法 |
| 34 | `1.2.3-rc.1` 做 patch 递增 | `1.2.3`（只去后缀，不进位） | `1.2.3` | **第五轮修复**：旧代码得 `1.2.4`；`1.2.0-rc.1` 做 minor 得 `1.2.0`、`1.0.0-rc.1` 做 major 得 `1.0.0` 同理 |
| 35 | `1.2.3-alpha` 做 prerelease 递增 | `1.2.3-alpha.0`（无数字时追加 `0`） | `1.2.3-alpha.0` | **第五轮修复**：旧代码得 `alpha.1`；`alpha.beta` 同理追加 `.0`，`alpha.1.beta` 递增最靠右数字得 `alpha.2.beta` |
| 36 | `1.2.3-rc.99999999999999999999` 做 prerelease 递增 | `1.2.3-rc.99999999999999999999.0`（超大数字段不递增、追加 `.0`） | 同左 | **第六轮修复**：旧代码递增得 `rc.100000000000000000000`；node 只 numberify 小于 MAX_SAFE_INTEGER 的标识符（递增口径保留）；比较按 SemVer 2.0.0 精确数值（第七轮修复，`rc.99999999999999999999` 小于 `rc.100000000000000000000`，node 按 double 判等、本库不跟） |

第三轮修复（2026-12-08）：复审指出 `>*` 被当成任意正式版、空子范围的
包含判断与申报承诺不符，且组合约束 `^1.2.3 >=2.0.0-alpha` 会误收
`2.0.0-alpha`。根因有三：`>*` 未展开为空集；caret / tilde / x-range /
连字符部分版本等生成上界写成了 `<X.Y.Z` 而非 node 的 `<X.Y.Z-0`；
`contains` 按数学空集子集作答而非 node `subset()` 的实际行为。现已
逐项对齐：`>*`、`<*` 为空，全部生成上界带 `-0`，`contains` 复刻
node `subset()` 的判定（包括它对空子范围的实际返回值，如 `*` 不包含
`(L, L.0)` 空洞与 `>*`）。第三轮差分 1277 个范围 × 4680 个版本、
382 组交集、55 组包含、115 个非法范围全部一致（修复前 166 个
mismatch）。

第三轮跟进（重交前自查）：node-semver 的 tilde 运算符是 `~>?`，
`~>1.2.3` 与 `~1.2.3` 同义，旧代码拒绝这一拼写。现已对齐
（`~>`、`~>=`、`~> =1.2.3`、`~ >1.2.3` 合法；`~>`、`~>>1.2.3`、
`~> = 1.2.3` 非法），并扫过相邻拼写（`=v1.2.3`、`v1.2.x`、
`1.2.3||2.0.0`、首尾空白、范围中构建元数据、连字符部分版本）
均与 node 一致。差分 harness 扩到 1277 个范围 × 4680 个版本、
382 组交集、55 组包含、115 个非法范围，全部一致。

最终拼写扫（重交前，2026-12-08）：把比较器拼写组合生成——运算符
（空、`=`、`>`、`<`、`>=`、`<=`、`~`、`^`、`~>`）× 前缀杂质
（`v`、`vv`、`=`、`v=`、`=v` 及空格变体等）× 版本形态（完整、部分、
通配、`1.*.3`、预发布、构建元数据），共 5040 种拼写，逐一与
node-semver 7.8.6 比对解析接受与否、满足性与判空，全部一致
（修复前 1161 处不一致）。补齐三类：`[v=]*` 前缀（`~vv1.2.3`、
`^v=1.2.3`、部分版本 `vv1.2` 合法，完整版本 `vv1.2.3` 仍非法）、
通配符后数字在 `~`/`^`/连字符下忽略（`~1.*.3` 合法，`1.*.3` 仍非法）、
孤立 `=` 只在 `~`/`^` 后加入（`> = 1.2.3` 非法，`~= 1.2.3` 合法）。
第三轮差分（1277 个范围 × 4680 个版本）与求解器差分（334 案例）
复跑仍全部一致。

第四轮修复（2026-12-09）：复审指出三点。其一，`range_ops.mbt` 的
`contains` 实现是逐段改写 node-semver 7.8.6 `ranges/subset.js`，
上游 ISC 版权/许可通知未随源码分发，Apache 许可不能替代——属实，
现已如实补齐：`range_ops.mbt` 文件头附 ISC 全文并标明派生范围，
仓库新增 `NOTICE`（含 `range.mbt` 范围文法/展开规则与 `bump.mbt`
递增语义的派生披露），原创代码仍为 Apache-2.0，派生部分为 ISC
（`moon.mod` 许可证记为 `Apache-2.0 AND ISC`）。其二，
`* || =2.0.0-alpha` 会接纳应排除的预发布：node 解析时 ANY 分支
吸收整个并集（该范围即 `*`），旧代码保留两分支。现解析与
`Range::union` 都按 node 解析器归一化（ANY 吸收并集、null 集在
并集中被丢弃、`>=0.0.0` 即 ANY）。其三，合法的 `1.x.x` 被拒绝：
通配符后通配符现合法（`1.x.x`、`x.x.x`、`*.x`），通配符后数字
仍按原规则（普通比较器拒绝、`~`/`^`/连字符忽略）。第四轮差分
1503 个范围 × 4680 个版本、387 组交集、62 组包含、126 个非法
范围、6300 种比较器拼写，全部一致；新增 3 个回归测试
（`round4-`）。

第五轮修复（2026-12-11）：复审指出 bump 结果与申报的 npm 语义不符：
`1.2.3-rc.1` 做 patch 递增旧代码得 `1.2.4`、`1.2.3-alpha` 做 prerelease
递增旧代码得 `1.2.3-alpha.1`，node-semver 对应结果是 `1.2.3` 与
`1.2.3-alpha.0`。根因是 bump 函数按朴素进位模型自写，未复刻
node-semver `inc()` 的预发布捷径。现已按 `functions/inc.js` 与
`classes/semver.js` 的 `inc('pre')` 逐项对齐：patch 对预发布版本只去
后缀、minor 对 `x.y.0-<pre>` 与 major 对 `x.0.0-<pre>` 只去后缀、
prerelease 递增最靠右的数字标识符（无数字时追加 `0`）、带 tag 时先通用
递增再按「tag 为前缀且下一位为数字」判定保留（点分多段 tag 如
`alpha.beta` 合法）。`bump_build` 不是 node `inc` 的一环，保持本库
标注递增语义不变。差分矩阵 11 个版本 × 8 种操作（含带 tag）共 88 格
与 node-semver 7.8.6 比对：修复前 22 处不一致，修复后全部一致；
新增 2 个回归测试（`round5-`）。

第六轮修复（2026-12-14）：复审指出
`1.2.3-rc.99999999999999999999` 做 prerelease 递增旧代码得
`1.2.3-rc.100000000000000000000`，node-semver 应为
`1.2.3-rc.99999999999999999999.0`。根因是 node 只把小于
`Number.MAX_SAFE_INTEGER`（9007199254740991）的数字标识符
numberify 为 JS number，达到或超过该界的保持字符串、inc 跳过。
现递增只作用于 numberify 范围内的标识符。差分核验：大数版本
递增 300 格与 node-semver 7.8.6 一致；新增 1 个回归测试
（`round6-`）。（同轮曾把数字标识符比较也对齐 node double 判等，
已被第七轮按 SemVer 2.0.0 精确数值比较取代，见下。）

第七轮修复（2026-12-15）：第六次复审明确否定第六轮把数字标识符比较
对齐 node double 的口径——「大数版本比较不符合申报承诺的 SemVer
2.0.0 完整数值排序规则。version.mbt 会把数值不同的预发布标识符判为
相等，申报书又将这种判等行为列为目标，与完整遵循标准的承诺冲突」。
现按 SemVer 2.0.0 第 11.4.1 条改回精确大整数数值比较：任意长数字
标识符先比有效长度、再字典序，`9007199254740992 <
9007199254740993`、`99999999999999999999 < 100000000000000000000`
均判小。口径分清：**版本排序遵循 SemVer 2.0.0 精确数值比较；bump
递增与范围语法兼容 node-semver**（递增仍只作用于小于
MAX_SAFE_INTEGER 的标识符、超大追加 `.0`，第六轮该部分保留）。
范围满足性随精确比较走，在超大标识符上与 node 有意不同——这是遵循
SemVer 标准的取舍，不再宣称该点与 node 一致。差分核验：600 组随机
大数标识符（混合长度、2^53 邻域、10 的幂邻域、近邻值）与 Python
精确整数 oracle 全部一致；与 node double 语义的差异 201 组，全部
是 node 判等而精确判不等，无其他类型差异。新增 1 个回归测试
（`round7-`，含排序与 satisfies 边界），大数比较白盒测试改精确断言。

## 测试

    moon test

86 个测试全部通过，覆盖：解析合法/非法输入与边界情况、semver.org 第 11 条官方排序链、
构建元数据忽略、`^`/`~`/通配/连字符/并集范围、预发布准入规则、
`max_satisfying` / `min_satisfying`、范围规范化渲染的往返一致性、
版本递增（含大数标识符的 node numberify 语义）、范围交集/并集/判空/包含（含仅预发布区间
`>1.2.3 <1.2.4` 为空的边界情况）、校验构造与排序，以及内部辅助函数的白盒测试。

有效 MoonBit 源码 1909 行（评审口径：非测试 `.mbt` 文件，去空行与 `//`
注释行；`moon test` 通过 86 个测试）。

## English summary

`suncoke/semver` is a strict Semantic Versioning 2.0.0 library for MoonBit:
parsing and validation, full spec-item-11 precedence, node-semver style
ranges (caret, tilde, hyphen, wildcards, unions) with the pre-release
admission rule, `max_satisfying` / `min_satisfying` resolution, range
algebra (`intersect`, `union`, `is_empty`, `contains`), npm-style version
bumping, and canonical range rendering. Zero dependencies. Run `moon test`
(86 tests) and `moon run cmd/main` for a demo.

## License

Apache-2.0 for the original code; the portions derived from
node-semver 7.8.6 (`range_ops.mbt` containment, `range.mbt` range
grammar/desugaring, `bump.mbt` bump semantics) are under the ISC
licence. See `LICENSE` and `NOTICE`.
