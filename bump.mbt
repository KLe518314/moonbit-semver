// Version bumping and validated construction.
//
// Attribution: bump semantics follow node-semver 7.8.6
// `functions/inc.js` conventions; see NOTICE for the ISC licence
// covering node-semver-derived portions of this project. The
// remaining original code is Apache-2.0 (see LICENSE).
//
// Bumps follow node-semver 7.8.6 `inc()` exactly, including its
// pre-release shortcuts: patch on a pre-release version just drops
// the suffix (`1.2.3-rc.1` becomes `1.2.3`), minor on `x.y.0-<pre>`
// just drops it, and major on `x.0.0-<pre>` just drops it; otherwise
// the bumped component grows and lower components reset. A
// pre-release bump increments the right-most numeric identifier
// wherever it sits (`alpha.1.beta` becomes `alpha.2.beta`) and
// appends `0` when there is none (`alpha` becomes `alpha.0`); on a
// release version it first moves to the next patch. Following
// node-semver's numberification, only identifiers below
// `Number.MAX_SAFE_INTEGER` (9007199254740991) count as numeric
// for the increment: `rc.99999999999999999999` is not incremented
// and becomes `rc.99999999999999999999.0`.

///|
/// Check one identifier list without joining it first. Returns an error
/// message when an identifier is empty, contains an illegal character,
/// or (for pre-release identifiers) is numeric with a leading zero.
/// An empty list is valid and means "no identifiers".
fn check_ids(ids : Array[String], numeric_no_leading_zero : Bool) -> String? {
  for part in ids {
    if part.length() == 0 {
      return Some("identifier must not be empty")
    }
    for c in part {
      if !is_id_char(c) {
        return Some("invalid character in identifier '" + part + "'")
      }
    }
    if numeric_no_leading_zero &&
      is_all_digits(part) &&
      part.length() > 1 &&
      part[0] == '0' {
      return Some(
        "numeric identifier '" + part + "' must not have a leading zero",
      )
    }
  }
  None
}

///|
/// Add one to a digit string without parsing it as an integer, so the
/// result never overflows: `"9"` becomes `"10"`, `"199"` becomes
/// `"200"`, and `"0"` becomes `"1"`.
fn increment_numeric_string(s : String) -> String {
  let digits : Array[Char] = []
  for c in s {
    digits.push(c)
  }
  let mut carry = true
  let mut i = digits.length() - 1
  while i >= 0 && carry {
    let d = digits[i].to_int() - '0'.to_int()
    if d == 9 {
      digits[i] = '0'
    } else {
      digits[i] = (d + 1 + '0'.to_int()).unsafe_to_char()
      carry = false
    }
    i = i - 1
  }
  if carry {
    let with_one : Array[Char] = ['1']
    for d in digits {
      with_one.push(d)
    }
    return String::from_array(with_one)
  }
  String::from_array(digits)
}

///|
/// Copy `ids` and increment its last identifier when it is numeric
/// (`rc.1` becomes `rc.2`); otherwise append `"1"` (`alpha` becomes
/// `alpha.1`). An empty list becomes `["1"]`. Used by `bump_build`.
fn increment_last_identifier(ids : Array[String]) -> Array[String] {
  let out : Array[String] = []
  for id in ids {
    out.push(id)
  }
  if out.length() == 0 {
    out.push("1")
    return out
  }
  let last = out[out.length() - 1]
  if is_all_digits(last) {
    out[out.length() - 1] = increment_numeric_string(last)
  } else {
    out.push("1")
  }
  out
}

///|
/// Whether `s` is a numeric identifier node-semver numberifies:
/// all digits with value below `Number.MAX_SAFE_INTEGER`
/// (9007199254740991). At or above that bound the identifier stays
/// a string in node-semver, so `inc` skips it exactly like an
/// alphanumeric identifier: `rc.9007199254740990` increments to
/// `rc.9007199254740991`, but `rc.9007199254740991` and
/// `rc.99999999999999999999` gain a trailing `.0` instead.
fn is_numberified_numeric(s : String) -> Bool {
  if !is_all_digits(s) {
    return false
  }
  if s.length() != 16 {
    return s.length() < 16
  }
  compare_ascii(s, "9007199254740991") < 0
}

///|
/// Copy `ids` and increment the right-most numberified numeric
/// identifier (see `is_numberified_numeric`), wherever it sits
/// (`alpha.1.beta` becomes `alpha.2.beta`, `rc.1` becomes `rc.2`,
/// `1.99999999999999999999` becomes `2.99999999999999999999`);
/// when no identifier qualifies, append `"0"` (`alpha` becomes
/// `alpha.0`, `rc.99999999999999999999` becomes
/// `rc.99999999999999999999.0`). An empty list becomes `["0"]`.
/// This mirrors node-semver's `pre` increment.
fn increment_rightmost_numeric(ids : Array[String]) -> Array[String] {
  let out : Array[String] = []
  for id in ids {
    out.push(id)
  }
  if out.length() == 0 {
    out.push("0")
    return out
  }
  let mut i = out.length() - 1
  while i >= 0 {
    if is_numberified_numeric(out[i]) {
      out[i] = increment_numeric_string(out[i])
      return out
    }
    i = i - 1
  }
  out.push("0")
  out
}

///|
/// A copy of this version with `prerelease` replaced. The identifiers
/// are validated with the pre-release rules of SemVer 2.0.0 item 9:
/// non-empty, ASCII alphanumerics and hyphens only, and no leading
/// zeroes on numeric identifiers. Passing an empty list clears the
/// pre-release suffix.
pub fn Version::with_prerelease(
  self : Version,
  prerelease : Array[String],
) -> Result[Version, String] {
  match check_ids(prerelease, true) {
    Some(e) => Err("invalid pre-release identifiers: " + e)
    None =>
      Ok(Version::{
        major: self.major,
        minor: self.minor,
        patch: self.patch,
        prerelease,
        build: self.build,
      })
  }
}

///|
/// A copy of this version with `build` replaced. Build identifiers
/// follow SemVer 2.0.0 item 10: non-empty, ASCII alphanumerics and
/// hyphens only, and leading zeroes are allowed. Passing an empty list
/// clears the build metadata.
pub fn Version::with_build(
  self : Version,
  build : Array[String],
) -> Result[Version, String] {
  match check_ids(build, false) {
    Some(e) => Err("invalid build identifiers: " + e)
    None =>
      Ok(Version::{
        major: self.major,
        minor: self.minor,
        patch: self.patch,
        prerelease: self.prerelease,
        build,
      })
  }
}

///|
/// A copy of this version without its pre-release suffix, e.g.
/// `1.2.3-rc.1` becomes `1.2.3`. Build metadata is kept.
pub fn Version::clear_prerelease(self : Version) -> Version {
  Version::{
    major: self.major,
    minor: self.minor,
    patch: self.patch,
    prerelease: [],
    build: self.build,
  }
}

///|
/// A copy of this version without its build metadata, e.g.
/// `1.2.3+build.5` becomes `1.2.3`. The pre-release suffix is kept.
pub fn Version::clear_build(self : Version) -> Version {
  Version::{
    major: self.major,
    minor: self.minor,
    patch: self.patch,
    prerelease: self.prerelease,
    build: [],
  }
}

///|
/// The next major release, following node-semver `inc(v, "major")`.
/// When the version is already a pre-release of the next major
/// (`1.0.0-rc.1`), the suffix is simply dropped and the core is kept;
/// otherwise major grows by one and minor/patch reset to zero. Any
/// pre-release and build metadata is dropped. `1.2.3` becomes
/// `2.0.0`; `1.2.3-rc.1` becomes `2.0.0`; `1.0.0-rc.1` becomes `1.0.0`.
pub fn Version::bump_major(self : Version) -> Version {
  if self.minor == 0 && self.patch == 0 && self.prerelease.length() > 0 {
    Version::new(self.major, 0, 0)
  } else {
    Version::new(self.major + 1, 0, 0)
  }
}

///|
/// The next minor release, following node-semver `inc(v, "minor")`.
/// When the version is already a pre-release of the next minor with
/// patch 0 (`1.2.0-rc.1`), the suffix is simply dropped; otherwise
/// minor grows by one and patch resets to zero. Any pre-release and
/// build metadata is dropped. `1.2.3` becomes `1.3.0`; `1.2.0-rc.1`
/// becomes `1.2.0`.
pub fn Version::bump_minor(self : Version) -> Version {
  if self.patch == 0 && self.prerelease.length() > 0 {
    Version::new(self.major, self.minor, 0)
  } else {
    Version::new(self.major, self.minor + 1, 0)
  }
}

///|
/// The next patch release, following node-semver `inc(v, "patch")`.
/// On a pre-release version the suffix is simply dropped and the core
/// is kept (`1.2.3-rc.1` becomes `1.2.3`); on a release version patch
/// grows by one (`1.2.3` becomes `1.2.4`). Any pre-release and build
/// metadata is dropped.
pub fn Version::bump_patch(self : Version) -> Version {
  if self.prerelease.length() > 0 {
    Version::new(self.major, self.minor, self.patch)
  } else {
    Version::new(self.major, self.minor, self.patch + 1)
  }
}

///|
/// The next pre-release, following node-semver
/// `inc(v, "prerelease")` exactly. A version that already carries a
/// pre-release keeps its core and increments the right-most numeric
/// identifier wherever it sits: `1.2.3-rc.1` becomes `1.2.3-rc.2` and
/// `1.2.3-alpha.1.beta` becomes `1.2.3-alpha.2.beta`. When there is
/// no numeric identifier, `0` is appended: `1.2.3-alpha` becomes
/// `1.2.3-alpha.0` and `1.2.3-alpha.beta` becomes
/// `1.2.3-alpha.beta.0`. A release version first moves to the next
/// patch and is tagged `-0`: `1.2.3` becomes `1.2.4-0`. Build
/// metadata is dropped.
pub fn Version::bump_prerelease(self : Version) -> Version {
  if self.prerelease.length() == 0 {
    Version::{
      major: self.major,
      minor: self.minor,
      patch: self.patch + 1,
      prerelease: ["0"],
      build: [],
    }
  } else {
    Version::{
      major: self.major,
      minor: self.minor,
      patch: self.patch,
      prerelease: increment_rightmost_numeric(self.prerelease),
      build: [],
    }
  }
}

///|
/// The next pre-release carrying the tag `tag`, following node-semver
/// `inc(v, "prerelease", tag)`. The generic pre-release increment
/// runs first — a release version moves to the next patch, an
/// existing pre-release grows its right-most numeric identifier (or
/// gains a trailing `0`) — and that result is kept only when it
/// already starts with `tag` followed by a numeric identifier:
/// `1.2.3-rc.1` with tag `"rc"` becomes `1.2.3-rc.2`, and
/// `1.2.3-alpha.1.beta` with tag `"alpha"` becomes
/// `1.2.3-alpha.2.beta`. Otherwise the pre-release is replaced by
/// `<tag>.0` on the (possibly patch-bumped) core: `1.2.3` becomes
/// `1.2.4-rc.0`, `1.2.3-beta.1` becomes `1.2.3-rc.0`, and `1.2.3-alpha`
/// with tag `"alpha"` becomes `1.2.3-alpha.0`. `tag` may contain
/// dots (`"alpha.beta"` turns `1.2.3` into `1.2.4-alpha.beta.0`);
/// every dot-separated part must be a valid pre-release identifier —
/// non-empty, ASCII alphanumerics and hyphens only, and no leading
/// zero on numeric parts — anything else is an `Err`. Build metadata
/// is dropped.
pub fn Version::next_prerelease(
  self : Version,
  tag : String,
) -> Result[Version, String] {
  let tag_ids = split_str(tag, ".")
  match check_ids(tag_ids, true) {
    Some(e) => return Err("invalid pre-release tag '" + tag + "': " + e)
    None => ()
  }
  // node-semver runs the generic pre-release increment first: on a
  // release version the core moves to the next patch tagged `-0`, on
  // a pre-release version the right-most numeric identifier grows (or
  // `0` is appended when there is none).
  let (major, minor, patch, pre) = if self.prerelease.length() == 0 {
    (self.major, self.minor, self.patch + 1, ["0"])
  } else {
    (
      self.major,
      self.minor,
      self.patch,
      increment_rightmost_numeric(self.prerelease),
    )
  }
  // The tag rule (node-semver `pre` case): keep that result only when
  // it already starts with `tag` and the identifier right after the
  // tag is numeric; otherwise replace the pre-release with `<tag>.0`.
  let mut keep = pre.length() > tag_ids.length()
  if keep {
    for i in 0..<tag_ids.length() {
      if pre[i] != tag_ids[i] {
        keep = false
      }
    }
    if keep && !is_all_digits(pre[tag_ids.length()]) {
      keep = false
    }
  }
  if keep {
    Ok(Version::{ major, minor, patch, prerelease: pre, build: [], })
  } else {
    let new_pre : Array[String] = []
    for id in tag_ids {
      new_pre.push(id)
    }
    new_pre.push("0")
    Ok(Version::{ major, minor, patch, prerelease: new_pre, build: [], })
  }
}

///|
/// The next build: the last numeric build identifier grows by one
/// (`1.2.3+build.5` becomes `1.2.3+build.6`); when the last build
/// identifier is not numeric, `"1"` is appended (`1.2.3+exp` becomes
/// `1.2.3+exp.1`); a version without build metadata gains `+1`. The
/// pre-release suffix is kept. Build metadata never affects precedence,
/// so this is a labelling operation for rebuilds of the same version.
pub fn Version::bump_build(self : Version) -> Version {
  Version::{
    major: self.major,
    minor: self.minor,
    patch: self.patch,
    prerelease: self.prerelease,
    build: increment_last_identifier(self.build),
  }
}
