// Blackbox tests for range algebra: intersect, union, is_empty,
// contains, and min_satisfying.

///|
fn parse_version(s : String) -> @semver.Version {
  match @semver.parse(s) {
    Ok(v) => v
    Err(e) => abort("parse(\{s}) unexpectedly failed: \{e}")
  }
}

///|
fn must_range(s : String) -> @semver.Range {
  match @semver.Range::parse(s) {
    Ok(r) => r
    Err(e) => abort("range parse(\{s}) failed: \{e}")
  }
}

///|
test "intersect narrows overlapping ranges" {
  let merged = must_range("^1.2.0").intersect(must_range(">=1.5.0 <2.0.0"))
  assert_eq(merged.to_string(), ">=1.5.0 <2.0.0")
  assert_true(merged.satisfies(parse_version("1.5.0")))
  assert_true(merged.satisfies(parse_version("1.9.9")))
  assert_true(!merged.satisfies(parse_version("1.4.9")))
  assert_true(!merged.satisfies(parse_version("2.0.0")))
}

///|
test "intersect of disjoint ranges is empty" {
  let merged = must_range("^1.0.0").intersect(must_range("^2.0.0"))
  assert_true(merged.is_empty())
  assert_true(!merged.satisfies(parse_version("1.5.0")))
  assert_true(!merged.satisfies(parse_version("2.5.0")))
  let also_empty = must_range(">2.0.0").intersect(must_range("<1.0.0"))
  assert_true(also_empty.is_empty())
}

///|
test "intersect keeps exact versions only inside both ranges" {
  let merged = must_range("=1.2.3").intersect(must_range(">=1.0.0 <2.0.0"))
  assert_true(merged.satisfies(parse_version("1.2.3")))
  assert_true(!merged.satisfies(parse_version("1.2.4")))
  let outside = must_range("=3.0.0").intersect(must_range(">=1.0.0 <2.0.0"))
  assert_true(outside.is_empty())
}

///|
test "intersect with star keeps the other range" {
  let merged = must_range("*").intersect(must_range("^1.0.0"))
  assert_true(merged.satisfies(parse_version("1.5.0")))
  assert_true(!merged.satisfies(parse_version("2.0.0")))
  assert_true(!merged.is_empty())
}

///|
test "intersect does not admit pre-releases one side rejects" {
  // The left side admits 1.2.3 pre-releases, the right side admits
  // none, so the intersection must admit none of them.
  let merged = must_range(">=1.2.3-alpha <2.0.0").intersect(
    must_range(">=1.0.0 <2.0.0"),
  )
  assert_eq(merged.to_string(), ">=1.2.3 <2.0.0")
  assert_true(!merged.satisfies(parse_version("1.2.3-beta")))
  assert_true(!merged.satisfies(parse_version("1.2.3-alpha")))
  assert_true(merged.satisfies(parse_version("1.2.3")))
  assert_true(merged.satisfies(parse_version("1.9.0")))
}

///|
test "intersect keeps pre-releases both sides admit" {
  let merged = must_range(">=1.2.3-alpha <2.0.0").intersect(
    must_range(">=1.2.3-beta <2.0.0"),
  )
  assert_eq(merged.to_string(), ">=1.2.3-beta <2.0.0")
  assert_true(merged.satisfies(parse_version("1.2.3-rc.1")))
  assert_true(merged.satisfies(parse_version("1.2.3-beta")))
  assert_true(!merged.satisfies(parse_version("1.2.3-alpha")))
}

///|
test "intersect of unions distributes over the sets" {
  let merged = must_range("^1.0.0 || ^2.0.0").intersect(
    must_range(">=1.5.0 <2.5.0"),
  )
  assert_true(merged.satisfies(parse_version("1.5.0")))
  assert_true(merged.satisfies(parse_version("2.4.0")))
  assert_true(!merged.satisfies(parse_version("1.4.0")))
  assert_true(!merged.satisfies(parse_version("2.5.0")))
  assert_true(!merged.is_empty())
}

///|
test "union admits either side" {
  let merged = must_range("^1.0.0").union(must_range("^2.0.0"))
  assert_eq(merged.to_string(), ">=1.0.0 <2.0.0-0 || >=2.0.0 <3.0.0-0")
  assert_true(merged.satisfies(parse_version("1.5.0")))
  assert_true(merged.satisfies(parse_version("2.5.0")))
  assert_true(!merged.satisfies(parse_version("3.0.0")))
  assert_true(!merged.satisfies(parse_version("0.9.0")))
}

///|
test "is_empty detects contradictory bounds" {
  assert_true(must_range(">2.0.0 <1.0.0").is_empty())
  assert_true(must_range(">=1.0.0 <1.0.0").is_empty())
  assert_true(must_range(">1.0.0 <=1.0.0").is_empty())
  assert_true(must_range("=1.0.0 >1.0.0").is_empty())
  assert_true(!must_range(">=1.0.0 <=1.0.0").is_empty())
  assert_true(!must_range("^1.0.0").is_empty())
  assert_true(!must_range("*").is_empty())
  assert_true(!must_range("").is_empty())
}

///|
test "is_empty detects pre-release-only intervals with no witness" {
  // Between 1.2.3 and 1.2.4 there is no release, and no comparator
  // admits a pre-release of 1.2.3, so nothing satisfies this range.
  assert_true(must_range(">1.2.3 <1.2.4").is_empty())
  // But once a comparator names a 1.2.3 pre-release, pre-releases of
  // that tuple are admitted and the range is no longer empty.
  assert_true(!must_range(">1.2.3-alpha <1.2.3").is_empty())
  assert_true(!must_range("=1.2.3-beta").is_empty())
  assert_true(!must_range(">=1.2.3-alpha <1.2.3").is_empty())
}

///|
test "contains checks interval coverage" {
  assert_true(must_range("^1.0.0").contains(must_range(">=1.2.0 <1.5.0")))
  assert_true(!must_range("^1.0.0").contains(must_range("^2.0.0")))
  assert_true(must_range(">=1.0.0 <2.0.0").contains(must_range("^1.2.3")))
  assert_true(
    !must_range(">=1.0.0 <2.0.0").contains(
      must_range(">=1.0.0 <2.0.0 || ^3.0.0"),
    ),
  )
  assert_true(must_range("*").contains(must_range("^1.0.0")))
  assert_true(must_range("^1.0.0").contains(must_range("^1.0.0")))
  assert_true(!must_range(">=1.2.0 <1.5.0").contains(must_range("^1.0.0")))
}

///|
test "contains respects pre-release admission" {
  // Both sides admit 1.2.3 pre-releases, so the narrower range is
  // contained.
  assert_true(
    must_range(">=1.2.3-alpha <2.0.0").contains(
      must_range(">=1.2.3-beta <1.5.0"),
    ),
  )
  // The outer range admits no pre-releases, so it cannot contain a
  // range that admits 1.2.3 pre-releases.
  assert_true(
    !must_range(">=1.0.0 <2.0.0").contains(must_range(">=1.2.3-alpha <1.5.0")),
  )
  // A range that only admits 1.2.3 pre-releases in an interval where
  // the outer range has no pre-release witness is contained, because
  // there is no pre-release version to disagree on.
  assert_true(
    must_range(">=1.0.0 <2.0.0").contains(must_range(">1.2.3 <1.2.4")),
  )
}

///|
test "contains with unions requires each set to be covered" {
  assert_true(
    must_range("^1.0.0 || ^2.0.0").contains(must_range("^1.2.0 || ^2.1.0")),
  )
  assert_true(
    !must_range("^1.0.0 || ^2.0.0").contains(must_range("^1.2.0 || ^3.0.0")),
  )
}

///|
test "min_satisfying picks lowest matching release" {
  let versions = [
    parse_version("1.2.3"),
    parse_version("1.4.0"),
    parse_version("1.5.0-beta"),
    parse_version("2.0.0"),
  ]
  let range = must_range("^1.0.0")
  match @semver.min_satisfying(versions, range) {
    Some(v) => assert_eq(v.to_string(), "1.2.3")
    None => abort("expected a satisfying version")
  }
  let none_range = must_range("^3.0.0")
  assert_true(@semver.min_satisfying(versions, none_range) is None)
  assert_true(@semver.min_satisfying([], range) is None)
}

///|
test "intersect and union roundtrip through rendering" {
  let merged = must_range("^1.0.0").intersect(must_range(">=1.2.0 <1.8.0"))
  let rendered = merged.to_string()
  assert_eq(rendered, ">=1.2.0 <1.8.0")
  assert_eq(must_range(rendered), merged)
  let joined = must_range("~1.2.0").union(must_range("~2.2.0"))
  assert_eq(joined.to_string(), ">=1.2.0 <1.3.0-0 || >=2.2.0 <2.3.0-0")
  assert_eq(must_range(joined.to_string()), joined)
}
