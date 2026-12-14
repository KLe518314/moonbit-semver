// Semantic Versioning 2.0.0 core type: parsing, validation, precedence.
//
// The implementation follows the SemVer 2.0.0 specification strictly:
// numeric identifiers must not contain leading zeroes, pre-release
// precedence follows spec item 11, and build metadata is validated
// but ignored for precedence.

///|
/// A parsed semantic version, e.g. `1.2.3-rc.1+build.5`.
#derive(Eq, Debug)
pub struct Version {
  major : Int32
  minor : Int32
  patch : Int32
  prerelease : Array[String]
  build : Array[String]
}

///|
/// Construct a release version without pre-release or build metadata.
/// Components are used as given; use `parse` when the input comes from
/// an untrusted string and must be validated first.
pub fn Version::new(major : Int32, minor : Int32, patch : Int32) -> Version {
  Version::{ major, minor, patch, prerelease: [], build: [], }
}

///|
/// Whether this version carries a pre-release suffix, e.g. `1.0.0-alpha`.
/// A pre-release version always has lower precedence than the same
/// version without the suffix (SemVer item 11).
pub fn Version::is_prerelease(self : Version) -> Bool {
  self.prerelease.length() > 0
}

///|
/// Render the canonical string form: `major.minor.patch[-pre][+build]`.
/// The result round-trips through `parse`: parsing it yields an equal
/// version.
pub fn Version::to_string(self : Version) -> String {
  let mut out = "\{self.major}.\{self.minor}.\{self.patch}"
  if self.prerelease.length() > 0 {
    out = out + "-" + join_strings(self.prerelease, ".")
  }
  if self.build.length() > 0 {
    out = out + "+" + join_strings(self.build, ".")
  }
  out
}

///|

///|
/// Split `s` on every occurrence of `sep`, returning owned strings.
fn split_str(s : String, sep : String) -> Array[String] {
  s.split(sep).map(fn(v) { v.to_owned() }).to_array()
}

///|
/// Split `s` on runs of whitespace (space, tab, newline, carriage
/// return), dropping empty pieces. node-semver splits comparator
/// lists on any whitespace run; splitting on `" "` only rejected a
/// tab-separated range such as `>=1.2.3\t<2.0.0`.
fn split_whitespace(s : String) -> Array[String] {
  let parts : Array[String] = []
  let mut start : Int32? = None
  let n = s.length()
  for i in 0..<n {
    let c = s[i]
    let is_ws = c == ' ' || c == '\t' || c == '\n' || c == '\r'
    if is_ws {
      match start {
        Some(b) => {
          parts.push(s.unsafe_substring(start=b, end=i))
          start = None
        }
        None => ()
      }
    } else if start is None {
      start = Some(i)
    }
  }
  match start {
    Some(b) => parts.push(s.unsafe_substring(start=b, end=n))
    None => ()
  }
  parts
}

///|
fn join_strings(parts : Array[String], sep : String) -> String {
  let mut out = ""
  for i, part in parts {
    if i > 0 {
      out = out + sep
    }
    out = out + part
  }
  out
}

///|
/// Whether `s` is a non-empty run of ASCII digits.
fn is_all_digits(s : String) -> Bool {
  if s.length() == 0 {
    return false
  }
  for c in s {
    if c < '0' || c > '9' {
      return false
    }
  }
  true
}

///|
/// Whether `c` may appear in a pre-release or build identifier:
/// ASCII alphanumerics and hyphen, per SemVer 2.0.0 items 9 and 10.
fn is_id_char(c : Char) -> Bool {
  (c >= '0' && c <= '9') ||
  (c >= 'A' && c <= 'Z') ||
  (c >= 'a' && c <= 'z') ||
  c == '-'
}

///|
/// Validate one dot-separated identifier list (pre-release or build).
/// `numeric_no_leading_zero` enforces the pre-release rule of item 9;
/// build identifiers (item 10) may contain leading zeroes.
fn valid_id_list(s : String, numeric_no_leading_zero : Bool) -> Array[String]? {
  let parts = split_str(s, ".")
  for part in parts {
    if part.length() == 0 {
      return None
    }
    for c in part {
      if !is_id_char(c) {
        return None
      }
    }
    if numeric_no_leading_zero &&
      is_all_digits(part) &&
      part.length() > 1 &&
      part[0] == '0' {
      return None
    }
  }
  Some(parts)
}

///|
/// Parse a core numeric component ("0", "1", "42"); leading zeroes and
/// non-digits are rejected, as required by SemVer 2.0.0 item 2.
fn parse_core_number(s : String) -> Int32? {
  if !is_all_digits(s) {
    return None
  }
  if s.length() > 1 && s[0] == '0' {
    return None
  }
  if s.length() > 9 {
    // Guard against overflow; real-world version components are small.
    return None
  }
  let mut n = 0
  for c in s {
    n = n * 10 + (c.to_int() - '0'.to_int())
  }
  Some(n)
}

///|
/// Parse a version string strictly following SemVer 2.0.0.
///
/// Accepts `major.minor.patch` with an optional `-prerelease` suffix and
/// an optional `+build` suffix; surrounding whitespace is trimmed.
/// Returns `Err` with a human-readable reason for any invalid input:
/// missing components, leading zeroes, empty identifiers, or illegal
/// characters. The error message quotes the offending input, e.g.
/// `parse("1.02.3")` fails with `invalid minor version '02' in version
/// '1.02.3'`.
pub fn parse(input : String) -> Result[Version, String] {
  let trimmed = input.trim().to_owned()
  // node-semver accepts one leading lowercase `v` (`v1.2.3`); `V`
  // and `vv` are rejected.
  let s = if trimmed.length() > 0 && trimmed[0] == 'v' {
    trimmed.unsafe_substring(start=1, end=trimmed.length())
  } else {
    trimmed
  }
  // Split off build metadata at the first '+'.
  let plus_parts = split_str(s, "+")
  let (before_build, build) = if plus_parts.length() <= 1 {
    (s, [])
  } else {
    let rest : Array[String] = []
    for i in 1..<plus_parts.length() {
      rest.push(plus_parts[i])
    }
    let build_str = join_strings(rest, "+")
    match valid_id_list(build_str, false) {
      Some(ids) => (plus_parts[0], ids)
      None =>
        return Err(
          "invalid build metadata '" + build_str + "' in version '" + s + "'",
        )
    }
  }
  // Split off the pre-release part at the first '-'.
  let dash = index_of_char(before_build, '-')
  let (core_str, prerelease) = match dash {
    Some(i) => {
      let pre_str = before_build.unsafe_substring(
        start=i + 1,
        end=before_build.length(),
      )

      match valid_id_list(pre_str, true) {
        Some(ids) => (before_build.unsafe_substring(start=0, end=i), ids)
        None =>
          return Err(
            "invalid pre-release '" + pre_str + "' in version '" + s + "'",
          )
      }
    }
    None => (before_build, [])
  }
  let parts = split_str(core_str, ".")
  if parts.length() != 3 {
    return Err(
      "version core must be major.minor.patch, got '" +
      core_str +
      "' in version '" +
      s +
      "'",
    )
  }
  let major = match parse_core_number(parts[0]) {
    Some(n) => n
    None =>
      return Err(
        "invalid major version '" + parts[0] + "' in version '" + s + "'",
      )
  }
  let minor = match parse_core_number(parts[1]) {
    Some(n) => n
    None =>
      return Err(
        "invalid minor version '" + parts[1] + "' in version '" + s + "'",
      )
  }
  let patch = match parse_core_number(parts[2]) {
    Some(n) => n
    None =>
      return Err(
        "invalid patch version '" + parts[2] + "' in version '" + s + "'",
      )
  }
  Ok(Version::{ major, minor, patch, prerelease, build, })
}

///|
/// Index of the first occurrence of `target` in `s`, if present.
fn index_of_char(s : String, target : Char) -> Int32? {
  let mut i = 0
  for c in s {
    if c == target {
      return Some(i)
    }
    i = i + 1
  }
  None
}

///|
/// Lexicographic comparison by character code, as SemVer requires.
/// (MoonBit's built-in `String` ordering is not plain lexicographic,
/// so identifiers must not be compared with `<` directly.)
fn compare_ascii(a : String, b : String) -> Int32 {
  let n = if a.length() < b.length() { a.length() } else { b.length() }
  for i in 0..<n {
    if a[i] != b[i] {
      return if a[i] < b[i] { -1 } else { 1 }
    }
  }
  if a.length() == b.length() {
    0
  } else if a.length() < b.length() {
    -1
  } else {
    1
  }
}

///|
/// The IEEE-754 double value of a digit string, as an exact
/// `(bit_length, mantissa)` key: `mantissa` holds the value rounded
/// to 53 significant bits (round-to-nearest, ties to even), scaled
/// so its top bit is bit 52, and `bit_length` is the position of
/// the highest set bit before scaling. Zero is `(0, 0)`; values
/// that overflow to Infinity share the key `(9999, 0)`. Comparing
/// keys lexicographically compares the doubles, without ever
/// materialising a float. This mirrors node-semver's
/// `compareIdentifiers`, which converts numeric identifiers with
/// JavaScript `+id`: `99999999999999999999` and
/// `100000000000000000000` both become `1e20` and compare equal.
fn numeric_id_double_key(s : String) -> (Int32, Int64) {
  // Binary representation, least significant bit first, by repeated
  // halving of the decimal digit array.
  let mut digits : Array[Int32] = []
  for c in s {
    digits.push(c.to_int() - '0'.to_int())
  }
  let bits : Array[Int32] = []
  let mut nonzero = false
  for d in digits {
    if d != 0 {
      nonzero = true
    }
  }
  while nonzero {
    let next : Array[Int32] = []
    let mut rem = 0
    for d in digits {
      let cur = rem * 10 + d
      next.push(cur / 2)
      rem = cur % 2
    }
    bits.push(rem)
    // Strip leading zeroes; an all-zero array ends the loop.
    let mut start = 0
    while start < next.length() && next[start] == 0 {
      start = start + 1
    }
    digits = []
    nonzero = false
    for i in start..<next.length() {
      digits.push(next[i])
      if next[i] != 0 {
        nonzero = true
      }
    }
  }
  let bit_length = bits.length()
  if bit_length == 0 {
    return (0, 0L)
  }
  if bit_length <= 53 {
    let mut mantissa = 0L
    let mut i = bit_length - 1
    while i >= 0 {
      mantissa = mantissa * 2L + bits[i].to_int64()
      i = i - 1
    }
    // Normalise so the top bit sits at bit 52.
    let mut shift = 53 - bit_length
    while shift > 0 {
      mantissa = mantissa * 2L
      shift = shift - 1
    }
    return (bit_length, mantissa)
  }
  // Keep the top 53 bits; the highest dropped bit is the round bit
  // and any set bit below it is sticky.
  let drop = bit_length - 53
  let mut mantissa = 0L
  let mut i = bit_length - 1
  while i >= drop {
    mantissa = mantissa * 2L + bits[i].to_int64()
    i = i - 1
  }
  let round_bit = bits[drop - 1] == 1
  let mut sticky = false
  let mut j = 0
  while j < drop - 1 {
    if bits[j] == 1 {
      sticky = true
    }
    j = j + 1
  }
  let mut length = bit_length
  if round_bit && (sticky || mantissa % 2L == 1L) {
    mantissa = mantissa + 1L
    if mantissa == 9007199254740992L {
      // Rounded up out of 53 bits: renormalise one exponent higher.
      mantissa = mantissa / 2L
      length = length + 1
    }
  }
  if length > 1024 {
    // Beyond the largest finite double: JavaScript `+id` is
    // Infinity, and every such identifier compares equal.
    return (9999, 0L)
  }
  (length, mantissa)
}

///|
/// Compare two numeric identifiers the way node-semver's
/// `compareIdentifiers` does: both sides convert to IEEE-754
/// doubles (`+id`) and the doubles compare. Ordinary identifiers
/// compare by exact numeric value; identifiers at or beyond
/// 2^53 lose integer precision, so `9007199254740992` and
/// `9007199254740993` compare equal, as do
/// `99999999999999999999` and `100000000000000000000`.
fn compare_numeric_strings(a : String, b : String) -> Int32 {
  let (a_length, a_mantissa) = numeric_id_double_key(a)
  let (b_length, b_mantissa) = numeric_id_double_key(b)
  if a_length != b_length {
    if a_length < b_length {
      return -1
    }
    return 1
  }
  if a_mantissa == b_mantissa {
    0
  } else if a_mantissa < b_mantissa {
    -1
  } else {
    1
  }
}

///|
/// Compare two pre-release identifier lists per SemVer 2.0.0 item 11.4.
fn compare_prerelease(a : Array[String], b : Array[String]) -> Int32 {
  if a.length() == 0 && b.length() == 0 {
    return 0
  }
  // A version without a pre-release has higher precedence.
  if a.length() == 0 {
    return 1
  }
  if b.length() == 0 {
    return -1
  }
  let n = if a.length() < b.length() { a.length() } else { b.length() }
  for i in 0..<n {
    let x = a[i]
    let y = b[i]
    if x == y {
      continue
    }
    let x_num = is_all_digits(x)
    let y_num = is_all_digits(y)
    if x_num && y_num {
      return compare_numeric_strings(x, y)
    }
    // Numeric identifiers have lower precedence than alphanumeric ones.
    if x_num {
      return -1
    }
    if y_num {
      return 1
    }
    return compare_ascii(x, y)
  }
  // All shared identifiers equal: the shorter list has lower precedence.
  if a.length() == b.length() {
    0
  } else if a.length() < b.length() {
    -1
  } else {
    1
  }
}

///|
/// Precedence comparison per SemVer 2.0.0 item 11. Build metadata is
/// ignored. Returns a negative number, zero, or a positive number.
/// The semver.org reference chain holds:
/// `1.0.0-alpha < 1.0.0-alpha.1 < 1.0.0-alpha.beta < 1.0.0-beta <
/// 1.0.0-beta.2 < 1.0.0-beta.11 < 1.0.0-rc.1 < 1.0.0`.
pub fn compare(a : Version, b : Version) -> Int32 {
  if a.major != b.major {
    return if a.major < b.major { -1 } else { 1 }
  }
  if a.minor != b.minor {
    return if a.minor < b.minor { -1 } else { 1 }
  }
  if a.patch != b.patch {
    return if a.patch < b.patch { -1 } else { 1 }
  }
  compare_prerelease(a.prerelease, b.prerelease)
}

///|
pub impl Compare for Version with fn compare(self, other) {
  compare(self, other)
}

///|
/// `a < b` in SemVer precedence. Equivalent to `compare(a, b) < 0`.
pub fn Version::lt(self : Version, other : Version) -> Bool {
  compare(self, other) < 0
}

///|
/// `a > b` in SemVer precedence. Equivalent to `compare(a, b) > 0`.
pub fn Version::gt(self : Version, other : Version) -> Bool {
  compare(self, other) > 0
}

///|
/// `a == b` in SemVer precedence. Build metadata is ignored, so
/// `1.0.0+build.1` equals `1.0.0+build.2` by precedence even though the
/// two values are not identical.
pub fn Version::eq(self : Version, other : Version) -> Bool {
  compare(self, other) == 0
}

///|
/// `a != b` in SemVer precedence. Equivalent to `!eq(a, b)`.
pub fn Version::ne(self : Version, other : Version) -> Bool {
  compare(self, other) != 0
}

///|
/// `a <= b` in SemVer precedence. Equivalent to `compare(a, b) <= 0`.
pub fn Version::le(self : Version, other : Version) -> Bool {
  compare(self, other) <= 0
}

///|
/// `a >= b` in SemVer precedence. Equivalent to `compare(a, b) >= 0`.
pub fn Version::ge(self : Version, other : Version) -> Bool {
  compare(self, other) >= 0
}

///|
/// The precedence comparison as a method, for chaining: `a.compare_to(b)`
/// is `compare(a, b)`. Negative means `a` precedes `b`, zero means they
/// tie in precedence, positive means `a` follows `b`.
pub fn Version::compare_to(self : Version, other : Version) -> Int32 {
  compare(self, other)
}

///|
/// Whether this is a stable release: no pre-release suffix.
/// `1.2.3` is stable; `1.2.3-rc.1` is not.
pub fn Version::is_stable(self : Version) -> Bool {
  self.prerelease.length() == 0
}

///|
/// Build a version from its components with validation, the checked
/// counterpart of `Version::new`. Components must be between 0 and
/// 999999999 (the same limit the parser enforces, so the result always
/// round-trips through `to_string` and `parse`); pre-release
/// identifiers follow SemVer item 9 (no leading zeroes on numeric
/// identifiers) and build identifiers follow item 10 (leading zeroes
/// allowed). Any violation is an `Err` naming the offending part.
pub fn Version::from_parts(
  major : Int32,
  minor : Int32,
  patch : Int32,
  prerelease : Array[String],
  build : Array[String],
) -> Result[Version, String] {
  if major < 0 || major > 999999999 {
    return Err("major version out of range: \{major}")
  }
  if minor < 0 || minor > 999999999 {
    return Err("minor version out of range: \{minor}")
  }
  if patch < 0 || patch > 999999999 {
    return Err("patch version out of range: \{patch}")
  }
  match check_ids(prerelease, true) {
    Some(e) => return Err("invalid pre-release identifiers: " + e)
    None => ()
  }
  match check_ids(build, false) {
    Some(e) => return Err("invalid build identifiers: " + e)
    None => ()
  }
  Ok(Version::{ major, minor, patch, prerelease, build, })
}

///|
/// A new array with the versions sorted ascending by SemVer precedence
/// (insertion sort; the input array is not modified). Equal-precedence
/// versions keep their relative order, and build metadata does not
/// affect the order. `["1.0.0-rc.1", "1.0.0", "0.9.9"]` sorts to
/// `["0.9.9", "1.0.0-rc.1", "1.0.0"]`.
pub fn Version::sort(versions : Array[Version]) -> Array[Version] {
  let out : Array[Version] = []
  for v in versions {
    out.push(v)
  }
  for i in 1..<out.length() {
    let current = out[i]
    let mut j = i - 1
    while j >= 0 && compare(out[j], current) > 0 {
      out[j + 1] = out[j]
      j = j - 1
    }
    out[j + 1] = current
  }
  out
}
