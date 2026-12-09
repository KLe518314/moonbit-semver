// Version bumping and validated construction.
//
// Attribution: bump semantics follow node-semver 7.8.6
// `functions/inc.js` conventions; see NOTICE for the ISC licence
// covering node-semver-derived portions of this project. The
// remaining original code is Apache-2.0 (see LICENSE).
//
// Bumps follow npm `semver.inc` conventions: a major/minor/patch bump
// resets the lower components and drops any pre-release and build
// metadata; a pre-release bump on a release version first moves to the
// next patch and tags it `-0` (or `-<tag>.0` when a tag is given).
// Numeric pre-release identifiers are incremented as digit strings, so
// arbitrarily long numbers (e.g. `rc.99999999999999999999`) never
// overflow.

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
/// Copy `ids` and increment its last numeric identifier (`rc.1` becomes
/// `rc.2`); when the last identifier is not numeric, append `"1"`
/// (`alpha` becomes `alpha.1`). An empty list becomes `["1"]`.
fn increment_last_numeric(ids : Array[String]) -> Array[String] {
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
/// The next major release: the major component grows by one, minor and
/// patch reset to zero, and any pre-release and build metadata is
/// dropped. `1.2.3` becomes `2.0.0`; `1.2.3-rc.1` becomes `2.0.0`.
pub fn Version::bump_major(self : Version) -> Version {
  Version::new(self.major + 1, 0, 0)
}

///|
/// The next minor release: the minor component grows by one, patch
/// resets to zero, and any pre-release and build metadata is dropped.
/// `1.2.3` becomes `1.3.0`; `1.2.3-rc.1` becomes `1.3.0`.
pub fn Version::bump_minor(self : Version) -> Version {
  Version::new(self.major, self.minor + 1, 0)
}

///|
/// The next patch release: the patch component grows by one, and any
/// pre-release and build metadata is dropped. `1.2.3` becomes `1.2.4`;
/// `1.2.3-rc.1` becomes `1.2.4`.
pub fn Version::bump_patch(self : Version) -> Version {
  Version::new(self.major, self.minor, self.patch + 1)
}

///|
/// The next pre-release, following npm `semver.inc(v, "prerelease")`.
/// A version that already carries a pre-release keeps its core and
/// increments the last numeric identifier: `1.2.3-rc.1` becomes
/// `1.2.3-rc.2`, `1.2.3-alpha` becomes `1.2.3-alpha.1`, and
/// `1.2.3-alpha.beta` becomes `1.2.3-alpha.beta.1`. A release version
/// first moves to the next patch and is tagged `-0`: `1.2.3` becomes
/// `1.2.4-0`. Build metadata is dropped.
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
      prerelease: increment_last_numeric(self.prerelease),
      build: [],
    }
  }
}

///|
/// The next pre-release carrying the tag `tag`, following npm
/// `semver.inc(v, "prerelease", tag)`. When the current pre-release is
/// already `<tag>.<number>` (e.g. `rc.1` for tag `"rc"`), the number
/// grows by one and the core is kept. Otherwise the version moves to
/// the next `<tag>.0`: a release version bumps its patch first
/// (`1.2.3` becomes `1.2.4-rc.0`), while a version with a different
/// pre-release keeps its core (`1.2.3-beta.1` becomes `1.2.3-rc.0`).
/// `tag` must be a single valid pre-release identifier; anything else
/// (empty, illegal characters, or a numeric identifier with a leading
/// zero) is an `Err`. Build metadata is dropped.
pub fn Version::next_prerelease(
  self : Version,
  tag : String,
) -> Result[Version, String] {
  match check_ids([tag], true) {
    Some(e) => return Err("invalid pre-release tag '" + tag + "': " + e)
    None => ()
  }
  if self.prerelease.length() == 2 &&
    self.prerelease[0] == tag &&
    is_all_digits(self.prerelease[1]) {
    return Ok(Version::{
      major: self.major,
      minor: self.minor,
      patch: self.patch,
      prerelease: [tag, increment_numeric_string(self.prerelease[1])],
      build: [],
    })
  }
  if self.prerelease.length() == 0 {
    Ok(Version::{
      major: self.major,
      minor: self.minor,
      patch: self.patch + 1,
      prerelease: [tag, "0"],
      build: [],
    })
  } else {
    Ok(Version::{
      major: self.major,
      minor: self.minor,
      patch: self.patch,
      prerelease: [tag, "0"],
      build: [],
    })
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
    build: increment_last_numeric(self.build),
  }
}
