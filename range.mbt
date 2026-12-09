// npm-style version ranges for MoonBit.
//
// Attribution: the range grammar, comparator desugaring rules and
// parser normalisation in this file follow node-semver 7.8.6
// (`classes/range.js`, `classes/comparator.js`, `internal/re.js`)
// closely -- partial versions, wildcards, caret/tilde and hyphen
// expansions, the `[v=]*` prefix rules, null-set/ANY normalisation
// and the pre-release admission rule are node-semver's semantics,
// reimplemented here so answers match node-semver exactly. That
// derived portion is distributed under the ISC licence in NOTICE
// (Copyright (c) Isaac Z. Schlueter and Contributors); the
// remaining original code in this project is Apache-2.0 (see
// LICENSE).
//
// A range is a `||`-separated union of comparator sets; a version
// satisfies the range when it satisfies every comparator of at least
// one set. Partial versions, wildcards, caret/tilde ranges and hyphen
// ranges are desugared into primitive comparators at parse time,
// following node-semver semantics — including its pre-release rule:
// a pre-release version only matches a set when some comparator in
// that set names a pre-release with the same major.minor.patch.

///|
#derive(Eq, Debug)
pub enum CompOp {
  OpEq
  OpGt
  OpGte
  OpLt
  OpLte
}

///|
/// One primitive comparison against a fixed version,
/// e.g. `>=1.2.0`.
#derive(Eq, Debug)
pub struct Comparator {
  op : CompOp
  version : Version
}

///|
/// A parsed range: a union of comparator sets. A version satisfies the
/// range when it satisfies every comparator of at least one set. An
/// empty set matches any release version (but no pre-release, per the
/// node-semver admission rule).
#derive(Eq, Debug)
pub struct Range {
  sets : Array[Array[Comparator]]
}

///|
fn cmp(op : CompOp, v : Version) -> Comparator {
  Comparator::{ op, version: v, }
}

///|
fn ver(major : Int32, minor : Int32, patch : Int32) -> Version {
  Version::{ major, minor, patch, prerelease: [], build: [], }
}

///|
fn ver_pre(
  major : Int32,
  minor : Int32,
  patch : Int32,
  pre : Array[String],
) -> Version {
  Version::{ major, minor, patch, prerelease: pre, build: [], }
}

///|
/// The lowest pre-release of a core: generated upper bounds use
/// `<X.Y.Z-0`, not `<X.Y.Z`, so a pre-release of the boundary core
/// (admitted by another comparator in the set) cannot slip through.
/// E.g. node-semver expands `^1.2.3` to `>=1.2.3 <2.0.0-0`, which is
/// why `^1.2.3 >=2.0.0-alpha` matches nothing.
fn ver_pre_zero(major : Int32, minor : Int32, patch : Int32) -> Version {
  ver_pre(major, minor, patch, ["0"])
}

///|
/// The comparator prefix of one token: `>=`, `^`, bare version, ...
priv enum CmpKind {
  KPlain
  KGt
  KGte
  KLt
  KLte
  KCaret
  KTilde
}

///|
/// Split a comparator token into its kind and version text.
/// node-semver's tilde operator is `~>?`: `~>1.2.3` is the same
/// tilde-class range as `~1.2.3` (the RubyGems spelling). Any
/// leading `v`/`=` junk in the version text is handled by
/// `parse_partial`, whose rules depend on the kind.
fn split_token(token : String) -> (CmpKind, String) {
  let n = token.length()
  if n >= 2 {
    let two = token.unsafe_substring(start=0, end=2)
    if two == ">=" {
      return (KGte, token.unsafe_substring(start=2, end=n))
    }
    if two == "<=" {
      return (KLte, token.unsafe_substring(start=2, end=n))
    }
    if two == "~>" {
      return (KTilde, token.unsafe_substring(start=2, end=n))
    }
  }
  if n >= 1 {
    match token[0] {
      '>' => (KGt, token.unsafe_substring(start=1, end=n))
      '<' => (KLt, token.unsafe_substring(start=1, end=n))
      '=' => (KPlain, token.unsafe_substring(start=1, end=n))
      '^' => (KCaret, token.unsafe_substring(start=1, end=n))
      '~' => (KTilde, token.unsafe_substring(start=1, end=n))
      _ => (KPlain, token)
    }
  } else {
    (KPlain, token)
  }
}

///|
/// A partially specified version from a range: each component may be
/// missing or a wildcard (`x`, `X`, `*`), represented as `None`.
priv struct Partial {
  major : Int32?
  minor : Int32?
  patch : Int32?
  prerelease : Array[String]
}

///|
fn parse_component(s : String) -> Result[Int32?, String] {
  if s == "x" || s == "X" || s == "*" {
    Ok(None)
  } else {
    match parse_core_number(s) {
      Some(n) => Ok(Some(n))
      None => Err("invalid version component in range: " + s)
    }
  }
}

///|

///|
/// Parse the version text of one comparator (or one hyphen-range
/// side), following node-semver's two grammar paths:
///
/// - Tilde/caret ranges and hyphen sides expand a partial version
///   directly, so a digit after a wildcard is ignored (`~1.*.3` and
///   `1.*.3 - 2` both mean the `1.x` span). A plain or `>`/`<`-class
///   comparator with a digit after a wildcard (`1.*.3`, `>1.*.3`)
///   is rejected. A wildcard after a wildcard is fine everywhere:
///   `1.x.x`, `x.x.x` and `*.x` are legal (node-semver accepts
///   them; a fourth component, `1.2.x.x`, is not).
/// - The version text may carry a leading run of `v`/`=` characters
///   (node-semver's XRANGEPLAIN prefix is `[v=\s]*`): always after
///   `~`/`~>`/`^` (`~vv1.2.3`, `^v=1.2.3`), and for partial versions
///   under every operator (`vv1.2`, `>=vv1.2`, `==1.2`). A full
///   version under a plain or `>`/`<`-class operator (or as a hyphen
///   side) goes through the strict comparator grammar instead: at
///   most one leading `v` (`v1.2.3`, `=v1.2.3`; `vv1.2.3` and
///   `v=1.2.3` are rejected).
fn parse_partial(
  text : String,
  digit_after_wildcard : Bool,
  lenient_prefix : Bool,
) -> Result[Partial, String] {
  let mut prefix_end = 0
  while prefix_end < text.length() &&
        (text[prefix_end] == 'v' || text[prefix_end] == '=') {
    prefix_end = prefix_end + 1
  }
  let prefix = text.unsafe_substring(start=0, end=prefix_end)
  let stripped = text.unsafe_substring(start=prefix_end, end=text.length())
  // Build metadata in a range is ignored, as in node-semver, but it
  // must still be well formed: `1.2.3+` and `1.2.3+build..x` are
  // rejected, as node-semver rejects them.
  let plus_parts = split_str(stripped, "+")
  let no_build = plus_parts[0]
  if plus_parts.length() > 1 {
    let rest : Array[String] = []
    for i in 1..<plus_parts.length() {
      rest.push(plus_parts[i])
    }
    let build_str = join_strings(rest, "+")
    if valid_id_list(build_str, false) is None {
      return Err("invalid build metadata in range: " + build_str)
    }
  }
  let dash = index_of_char(no_build, '-')
  let (core_str, prerelease) = match dash {
    Some(i) => {
      let pre_str = no_build.unsafe_substring(
        start=i + 1,
        end=no_build.length(),
      )

      match valid_id_list(pre_str, true) {
        Some(ids) => (no_build.unsafe_substring(start=0, end=i), ids)
        None => return Err("invalid pre-release in range: " + pre_str)
      }
    }
    None => (no_build, [])
  }
  let parts = split_str(core_str, ".")
  if parts.length() > 3 {
    return Err("too many components in range version: " + text)
  }
  let comps : Array[Int32?] = []
  let mut wildcard_seen = false
  for part in parts {
    if wildcard_seen {
      // A wildcard after a wildcard (`1.x.x`, `x.x.x`) is legal
      // under every operator. A digit after a wildcard is ignored
      // where the caller expands the partial directly (tilde/caret,
      // hyphen sides) and rejected for plain and `>`/`<`-class
      // comparators. The component must still be well formed
      // either way (`~1.*.03` is rejected).
      match parse_component(part) {
        Ok(None) => comps.push(None)
        Ok(Some(_)) =>
          if digit_after_wildcard {
            comps.push(None)
          } else {
            return Err("version component after wildcard in range: " + part)
          }
        Err(e) => return Err(e)
      }
    } else {
      match parse_component(part) {
        Ok(Some(n)) => comps.push(Some(n))
        Ok(None) => {
          wildcard_seen = true
          comps.push(None)
        }
        Err(e) => return Err(e)
      }
    }
  }
  // Strict-prefix path: a full version outside tilde/caret allows at
  // most one leading `v` (see the grammar note above).
  let is_full = parts.length() == 3 &&
    comps[0] is Some(_) &&
    comps[1] is Some(_) &&
    comps[2] is Some(_)
  if is_full && !lenient_prefix && prefix != "" && prefix != "v" {
    return Err("invalid version prefix in range: " + text)
  }
  while comps.length() < 3 {
    comps.push(None)
  }
  // node-semver allows a pre-release suffix only when all three core
  // components are written out: `1.2.x-alpha` and `~1.*.3-alpha` are
  // valid, but `1.x-alpha`, `x-alpha`, `1.2-alpha` and `~*.3-alpha`
  // are rejected.
  if prerelease.length() > 0 && parts.length() < 3 {
    return Err("pre-release requires major.minor.patch in range: " + text)
  }
  Ok(Partial::{ major: comps[0], minor: comps[1], patch: comps[2], prerelease, })
}

///|
/// The lowest version a partial can denote: missing components are 0,
/// and a full partial keeps its pre-release.
fn low_bound(p : Partial) -> Version {
  match (p.major, p.minor, p.patch) {
    (Some(a), Some(b), Some(c)) => ver_pre(a, b, c, p.prerelease)
    (Some(a), Some(b), _) => ver(a, b, 0)
    (Some(a), _, _) => ver(a, 0, 0)
    _ => ver(0, 0, 0)
  }
}

///|
/// Desugar one comparator token into primitive comparators,
/// following node-semver's rules for partial versions.
fn desugar_token(token : String) -> Result[Array[Comparator], String] {
  let (kind, text) = split_token(token)
  let tilde_caret = match kind {
    KCaret | KTilde => true
    _ => false
  }
  let p = match parse_partial(text, tilde_caret, tilde_caret) {
    Ok(p) => p
    Err(e) => return Err(e)
  }
  let out : Array[Comparator] = []
  match kind {
    KPlain =>
      match (p.major, p.minor, p.patch) {
        (Some(a), Some(b), Some(c)) =>
          out.push(cmp(OpEq, ver_pre(a, b, c, p.prerelease)))
        (Some(a), Some(b), None) => {
          out.push(cmp(OpGte, ver(a, b, 0)))
          out.push(cmp(OpLt, ver_pre_zero(a, b + 1, 0)))
        }
        (Some(a), None, _) => {
          out.push(cmp(OpGte, ver(a, 0, 0)))
          out.push(cmp(OpLt, ver_pre_zero(a + 1, 0, 0)))
        }
        _ => ()
      }
    KGt =>
      match (p.major, p.minor, p.patch) {
        (Some(a), Some(b), Some(c)) =>
          out.push(cmp(OpGt, ver_pre(a, b, c, p.prerelease)))
        (Some(a), Some(b), None) => out.push(cmp(OpGte, ver(a, b + 1, 0)))
        (Some(a), None, _) => out.push(cmp(OpGte, ver(a + 1, 0, 0)))
        // `>*` / `>x` matches nothing, exactly like `<*`: node-semver
        // expands both to `<0.0.0-0`. (`>=*`, `<=*`, `=*`, `^*`, `~*`
        // are `*`.)
        _ => out.push(cmp(OpLt, ver_pre_zero(0, 0, 0)))
      }
    KGte =>
      match p.major {
        Some(_) => out.push(cmp(OpGte, low_bound(p)))
        None => ()
      }
    KLt =>
      match (p.major, p.minor, p.patch) {
        (Some(a), Some(b), Some(c)) =>
          out.push(cmp(OpLt, ver_pre(a, b, c, p.prerelease)))
        (Some(a), Some(b), None) => out.push(cmp(OpLt, ver_pre_zero(a, b, 0)))
        (Some(a), None, _) => out.push(cmp(OpLt, ver_pre_zero(a, 0, 0)))
        // `<*` matches nothing: nothing is below 0.0.0-0.
        _ => out.push(cmp(OpLt, ver_pre_zero(0, 0, 0)))
      }
    KLte =>
      match (p.major, p.minor, p.patch) {
        (Some(a), Some(b), Some(c)) =>
          out.push(cmp(OpLte, ver_pre(a, b, c, p.prerelease)))
        (Some(a), Some(b), None) =>
          out.push(cmp(OpLt, ver_pre_zero(a, b + 1, 0)))
        (Some(a), None, _) => out.push(cmp(OpLt, ver_pre_zero(a + 1, 0, 0)))
        _ => ()
      }
    KCaret =>
      match (p.major, p.minor, p.patch) {
        (Some(a), Some(b), Some(c)) => {
          out.push(cmp(OpGte, ver_pre(a, b, c, p.prerelease)))
          if a > 0 {
            out.push(cmp(OpLt, ver_pre_zero(a + 1, 0, 0)))
          } else if b > 0 {
            out.push(cmp(OpLt, ver_pre_zero(0, b + 1, 0)))
          } else {
            out.push(cmp(OpLt, ver_pre_zero(0, 0, c + 1)))
          }
        }
        (Some(a), Some(b), None) => {
          out.push(cmp(OpGte, ver(a, b, 0)))
          if a == 0 {
            out.push(cmp(OpLt, ver_pre_zero(0, b + 1, 0)))
          } else {
            out.push(cmp(OpLt, ver_pre_zero(a + 1, 0, 0)))
          }
        }
        (Some(a), None, _) => {
          out.push(cmp(OpGte, ver(a, 0, 0)))
          out.push(cmp(OpLt, ver_pre_zero(a + 1, 0, 0)))
        }
        _ => ()
      }
    KTilde =>
      match (p.major, p.minor, p.patch) {
        (Some(a), Some(b), Some(c)) => {
          out.push(cmp(OpGte, ver_pre(a, b, c, p.prerelease)))
          out.push(cmp(OpLt, ver_pre_zero(a, b + 1, 0)))
        }
        (Some(a), Some(b), None) => {
          out.push(cmp(OpGte, ver(a, b, 0)))
          out.push(cmp(OpLt, ver_pre_zero(a, b + 1, 0)))
        }
        (Some(a), None, _) => {
          out.push(cmp(OpGte, ver(a, 0, 0)))
          out.push(cmp(OpLt, ver_pre_zero(a + 1, 0, 0)))
        }
        _ => ()
      }
  }
  Ok(out)
}

///|
/// Desugar a hyphen range `A - B` (node-semver semantics):
/// `1.2.3 - 2.3` means `>=1.2.3 <2.4.0-0`.
fn desugar_hyphen(
  from_text : String,
  to_text : String,
) -> Result[Array[Comparator], String] {
  let from = match parse_partial(from_text, true, false) {
    Ok(p) => p
    Err(e) => return Err(e)
  }
  let to = match parse_partial(to_text, true, false) {
    Ok(p) => p
    Err(e) => return Err(e)
  }
  let out : Array[Comparator] = []
  match from.major {
    Some(_) => out.push(cmp(OpGte, low_bound(from)))
    None => ()
  }
  match (to.major, to.minor, to.patch) {
    (Some(a), Some(b), Some(c)) =>
      out.push(cmp(OpLte, ver_pre(a, b, c, to.prerelease)))
    (Some(a), Some(b), None) => out.push(cmp(OpLt, ver_pre_zero(a, b + 1, 0)))
    (Some(a), None, _) => out.push(cmp(OpLt, ver_pre_zero(a + 1, 0, 0)))
    _ => ()
  }
  Ok(out)
}

///|
/// Parse one comparator set: either a hyphen range or a
/// whitespace-separated list of comparators (logical AND).
fn parse_set(set_str : String) -> Result[Array[Comparator], String] {
  let trimmed = set_str.trim().to_owned()
  if trimmed.length() == 0 {
    return Ok([])
  }
  let hyphen_parts = split_str(trimmed, " - ")
  if hyphen_parts.length() == 2 {
    return desugar_hyphen(
      hyphen_parts[0].trim().to_owned(),
      hyphen_parts[1].trim().to_owned(),
    )
  }
  if hyphen_parts.length() > 2 {
    return Err("malformed hyphen range: " + trimmed)
  }
  // A hyphen range separated by other whitespace (tabs, newlines):
  // node-semver accepts `1.2.3\t-\t2.3.4` as a hyphen range.
  let tokens = split_whitespace(trimmed)
  if tokens.length() == 3 && tokens[1] == "-" {
    return desugar_hyphen(tokens[0], tokens[2])
  }
  let out : Array[Comparator] = []
  // node-semver allows whitespace between an operator and its version
  // (`>= 1.2.3`, `> =1.2.3`): a token that is only an operator joins
  // with the token that follows it. The tilde/caret spellings with a
  // trailing `=` join too (`~= 1.2.3`, `^= 1.2.3`, `~>= 1.2.3`),
  // but `~== 1.2.3` and `~v 1.2.3` do not.
  let mut pending = ""
  for token in tokens {
    // A lone `=` token joins only directly after `~` or `^`
    // (`~ = 1.2.3` is a tilde range). After any other pending
    // operator node-semver rejects it: `> = 1.2.3`, `< = 1.2.3`,
    // `>= = 1.2.3`, `= = 1.2.3`, `~> = 1.2.3`, `~ = = 1.2.3`.
    // (Without the space, `> =1.2.3` is `>=1.2.3` and accepted.)
    if token == "=" && pending.length() > 0 && pending != "~" && pending != "^" {
      return Err("malformed range: " + trimmed)
    }
    if token == ">=" ||
      token == "<=" ||
      token == ">" ||
      token == "<" ||
      token == "=" ||
      token == "^" ||
      token == "~" ||
      token == "~>" ||
      token == "~=" ||
      token == "^=" ||
      token == "~>=" {
      pending = pending + token
      continue
    }
    match desugar_token(pending + token) {
      Ok(cs) =>
        for c in cs {
          out.push(c)
        }
      Err(e) => return Err(e)
    }
    pending = ""
  }
  if pending.length() > 0 {
    return Err("dangling operator in range: " + trimmed)
  }
  Ok(out)
}

///|
/// Parse a range string such as `^1.2.0 || ~2.3.0`,
/// `1.2.3 - 2.3.4`, or `>=1.0.0 <2.0.0`.
///
/// Supported syntax: exact versions (`1.2.3`), `>` / `>=` / `<` / `<=`
/// comparators, partial versions (`1.2`, `1`), wildcards (`1.2.x`, `*`),
/// caret (`^`) and tilde (`~`, also spelled `~>`) ranges, hyphen ranges (`A - B`), AND sets
/// separated by spaces, and `||` unions. Build metadata in a range is
/// ignored, as in node-semver. The parsed sets are normalised as
/// node-semver's parser normalises them: a set containing the null
/// comparator `<0.0.0-0` collapses to it, `>=0.0.0` is ANY, null
/// sets are dropped from a union that has another set, and an ANY
/// set absorbs the whole union -- so `* || =2.0.0-alpha` parses as
/// `*` and does not admit `2.0.0-alpha`. Errors quote the
/// offending range.
pub fn Range::parse(input : String) -> Result[Range, String] {
  let sets : Array[Array[Comparator]] = []
  for set_str in split_str(input, "||") {
    match parse_set(set_str) {
      Ok(set) => sets.push(set)
      Err(e) => return Err(e + " in range '" + input + "'")
    }
  }
  if sets.length() == 0 {
    sets.push([])
  }
  Ok(Range::{ sets: normalize_sets(sets), })
}

///|
fn comparator_test(c : Comparator, v : Version) -> Bool {
  let ord = compare(v, c.version)
  match c.op {
    OpEq => ord == 0
    OpGt => ord > 0
    OpGte => ord >= 0
    OpLt => ord < 0
    OpLte => ord <= 0
  }
}

///|
fn set_satisfies(set : Array[Comparator], v : Version) -> Bool {
  for c in set {
    if !comparator_test(c, v) {
      return false
    }
  }
  // node-semver pre-release rule: a pre-release version is admitted
  // only if some comparator in the set names a pre-release with the
  // same major.minor.patch tuple.
  if v.prerelease.length() > 0 {
    let mut admitted = false
    for c in set {
      if c.version.prerelease.length() > 0 &&
        c.version.major == v.major &&
        c.version.minor == v.minor &&
        c.version.patch == v.patch {
        admitted = true
      }
    }
    if !admitted {
      return false
    }
  }
  true
}

///|
/// Render one comparator in canonical form, e.g. `>=1.2.0`.
pub fn Comparator::to_string(self : Comparator) -> String {
  let op_str = match self.op {
    OpEq => "="
    OpGt => ">"
    OpGte => ">="
    OpLt => "<"
    OpLte => "<="
  }
  op_str + self.version.to_string()
}

///|
/// Render the range in canonical form: the comparators of each set
/// joined by spaces, and the sets joined by ` || `. An empty set
/// (matches every release) renders as `*`. The result parses back to
/// an equal range.
pub fn Range::to_string(self : Range) -> String {
  let set_strs : Array[String] = []
  for set in self.sets {
    if set.length() == 0 {
      set_strs.push("*")
    } else {
      let parts : Array[String] = []
      for c in set {
        parts.push(c.to_string())
      }
      set_strs.push(join_strings(parts, " "))
    }
  }
  join_strings(set_strs, " || ")
}

///|
/// Whether `v` satisfies this range. Pre-release versions are admitted
/// only when some comparator in a satisfied set names a pre-release
/// with the same `major.minor.patch` (the node-semver rule).
pub fn Range::satisfies(self : Range, v : Version) -> Bool {
  for set in self.sets {
    if set_satisfies(set, v) {
      return true
    }
  }
  false
}

///|
/// Convenience: parse both strings and test satisfaction in one call.
/// Returns `Err` when either the version or the range fails to parse.
pub fn check(version : String, range : String) -> Result[Bool, String] {
  let v = match parse(version) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let r = match Range::parse(range) {
    Ok(r) => r
    Err(e) => return Err(e)
  }
  Ok(r.satisfies(v))
}

///|
/// The highest version (by SemVer precedence) in `versions` that
/// satisfies `range`, if any. Returns `None` when no version matches.
/// Pre-release candidates are admitted only under the same rule as
/// `Range::satisfies`.
pub fn max_satisfying(versions : Array[Version], range : Range) -> Version? {
  let mut best : Version? = None
  for v in versions {
    if range.satisfies(v) {
      match best {
        None => best = Some(v)
        Some(b) => if compare(v, b) > 0 { best = Some(v) }
      }
    }
  }
  best
}
