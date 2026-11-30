# suncoke/semver

一个严格遵循 [Semantic Versioning 2.0.0](https://semver.org/) 规范的 MoonBit
语义化版本库：版本解析、优先级比较，以及 node-semver 风格的版本范围
（`^`、`~`、连字符范围、通配符、`||` 并集）与满足性检查。零依赖，仅使用
MoonBit 核心库。

> 本项目为 **2026 MoonBit 国产基础软件生态开源大赛 · 11 月黑客松**（新项目方向）
> 参赛作品。11 月主题是「让 AI 写得更顺畅，也让软件经得起检验」——本库的每一处
> 规范细节都有对应测试用例，包括 semver.org 第 11 条的官方排序链和 node-semver
> 的预发布准入规则。

## 功能

- **严格解析**：`major.minor.patch[-prerelease][+build]`，按规范拒绝前导零、
  空标识符、非法字符，并给出可读的错误信息。
- **规范优先级**：实现 SemVer 2.0.0 第 11 条完整规则——数字标识符按数值比较
  （超长数字串也不会溢出）、数字标识符低于字母标识符、构建元数据不参与比较。
- **版本范围**：精确版本、`>`/`>=`/`<`/`<=`、部分版本（`1.2`、`1`）、
  通配符（`1.2.x`、`*`）、`^` 与 `~` 范围、连字符范围（`1.2.3 - 2.3.4`）、
  空格连接的 AND 集合、`||` 并集。
- **预发布准入规则**：与 node-semver 一致——预发布版本仅当某个比较器以相同
  `major.minor.patch` 命名了预发布时才会被范围接纳。
- **max_satisfying**：从候选版本中选出满足范围的最高版本（包管理器解析核心操作）。
- **规范化渲染**：`Range::to_string` 把解析后的范围渲染回标准形式
  （如 `^1.2.0` → `>=1.2.0 <2.0.0`），渲染结果可重新解析为等价范围。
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

## API 概览

| API | 说明 |
| --- | --- |
| `parse(String) -> Result[Version, String]` | 严格解析版本字符串 |
| `Version::new(Int, Int, Int) -> Version` | 构造正式版本 |
| `Version::to_string() -> String` | 规范字符串形式 |
| `Version::is_prerelease() -> Bool` | 是否带预发布后缀 |
| `compare(Version, Version) -> Int` | 按 SemVer 优先级比较 |
| `Version::lt / gt` | 小于 / 大于（按优先级） |
| `Range::parse(String) -> Result[Range, String]` | 解析范围字符串 |
| `Range::satisfies(Version) -> Bool` | 版本是否满足范围 |
| `check(String, String) -> Result[Bool, String]` | 一步到位的字符串版检查 |
| `max_satisfying(Array[Version], Range) -> Version?` | 满足范围的最高版本 |
| `Range::to_string() -> String` | 把范围渲染回标准形式 |

## 测试

    moon test

23 个测试全部通过，覆盖：解析合法/非法输入与边界情况、semver.org 第 11 条官方排序链、
构建元数据忽略、`^`/`~`/通配/连字符/并集范围、预发布准入规则、
`max_satisfying`、范围规范化渲染的往返一致性，以及内部辅助函数的白盒测试。

## English summary

`suncoke/semver` is a strict Semantic Versioning 2.0.0 library for MoonBit:
parsing and validation, full spec-item-11 precedence, node-semver style
ranges (caret, tilde, hyphen, wildcards, unions) with the pre-release
admission rule, `max_satisfying` resolution, and canonical range rendering.
Zero dependencies. Run `moon test` (23 tests) and `moon run cmd/main` for a demo.

## License

Apache-2.0
