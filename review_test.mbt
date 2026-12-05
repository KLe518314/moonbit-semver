// Regression tests for the December review rejections: exact
// node-semver range semantics. Every case below is a counterexample
// found by differential testing against node-semver (semver@7.8.6);
// each test name states the reviewer-cited problem class it guards.

///|
fn review_range(s : String) -> @semver.Range {
  match @semver.Range::parse(s) {
    Ok(r) => r
    Err(e) => abort("range parse(\{s}) failed: \{e}")
  }
}

///|
fn review_version(s : String) -> @semver.Version {
  match @semver.parse(s) {
    Ok(v) => v
    Err(e) => abort("parse(\{s}) unexpectedly failed: \{e}")
  }
}

///|
fn review_reject(s : String) -> Unit {
  match @semver.Range::parse(s) {
    Ok(r) => abort("range parse(\{s}) unexpectedly succeeded: \{r.to_string()}")
    Err(_) => ()
  }
}

///|
test "review-is-empty: <1.2.3 admits 0.0.0, not empty" {
  let r = review_range("<1.2.3")
  assert_true(!r.is_empty())
  assert_true(r.satisfies(review_version("0.0.0")))
}

///|
test "review-is-empty: <2.0.0 admits 0.0.0, not empty" {
  let r = review_range("<2.0.0")
  assert_true(!r.is_empty())
  assert_true(r.satisfies(review_version("0.0.0")))
}

///|
test "review-is-empty: <=1.2.x-alpha admits 0.0.0, not empty" {
  let r = review_range("<=1.2.x-alpha")
  assert_true(!r.is_empty())
  assert_true(r.satisfies(review_version("0.0.0")))
}

///|
test "review-is-empty: narrow prerelease interval admits 1.2.3-alpha.0" {
  let r = review_range(">1.2.3-alpha <1.2.3-alpha.1")
  assert_true(!r.is_empty())
  assert_true(r.satisfies(review_version("1.2.3-alpha.0")))
  assert_true(!r.satisfies(review_version("1.2.3-alpha")))
  assert_true(!r.satisfies(review_version("1.2.3-alpha.1")))
}

///|
test "review-is-empty: >1.2.3 <1.2.4 is empty (no admitted witness)" {
  assert_true(review_range(">1.2.3 <1.2.4").is_empty())
}

///|
test "review-is-empty: pinned prerelease set is not empty" {
  let r = review_range("=1.2.3-beta")
  assert_true(!r.is_empty())
  assert_true(r.satisfies(review_version("1.2.3-beta")))
}

///|
test "review-contains: * does not contain 1.2.3-alpha" {
  assert_true(!review_range("*").contains(review_range("1.2.3-alpha")))
}

///|
test "review-contains: prerelease interval contains its own narrow sub-range" {
  assert_true(
    review_range(">=1.2.3-alpha <1.2.3").contains(
      review_range(">=1.2.3-beta <1.2.3"),
    ),
  )
}

///|
test "review-parse: prerelease on a partial without minor is rejected" {
  review_reject("1.x-alpha")
  review_reject("x-alpha")
  review_reject("1.*-alpha")
  review_reject("1.x-alpha - 2.0.0")
}

///|
test "review-parse: number after a wildcard is rejected" {
  review_reject("1.*.3")
  review_reject("*.3")
}

///|
test "review-parse: empty or malformed build metadata is rejected" {
  review_reject("1.2.3+")
  review_reject("1.2.3+build..x")
  review_reject("1.2.3-alpha+build..x")
}

///|
test "review-parse: prerelease on a partial with major.minor is accepted" {
  let r = review_range("1.2.x-alpha")
  assert_true(r.satisfies(review_version("1.2.0")))
  assert_true(!r.satisfies(review_version("1.2.3-alpha")))
  assert_true(review_range("1.2.*-alpha").satisfies(review_version("1.2.0")))
  assert_true(review_range(">=1.2.x-alpha").satisfies(review_version("1.2.0")))
}

///|
test "review-parse: leading v and spaces after an operator are accepted" {
  assert_true(review_range("v1.2.3").satisfies(review_version("1.2.3")))
  assert_true(review_range("=v1.2.3").satisfies(review_version("1.2.3")))
  assert_true(review_range("v1.2.x").satisfies(review_version("1.2.0")))
  assert_true(review_range(">= 1.2.3").satisfies(review_version("1.2.3")))
  assert_true(review_range("> =1.2.3").satisfies(review_version("1.2.4")))
  assert_true(review_range("= 1.2.3").satisfies(review_version("1.2.3")))
  assert_true(
    review_range(">= 1.2.3 < 2.0.0").satisfies(review_version("1.5.0")),
  )
  assert_eq(review_version("v1.2.3").to_string(), "1.2.3")
}

///|
test "review-parse: uppercase V and double v are rejected" {
  review_reject("V1.2.3")
  review_reject("vv1.2.3")
}
