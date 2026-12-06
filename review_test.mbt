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

///|
test "review2-is-empty: open prerelease interval (L, L.0) is empty" {
  // Pre-release order is not dense: L.0 is the immediate successor of
  // L, so an open interval (L, L.0) holds no pre-release at all.
  // node-semver agrees: each of these matches nothing.
  assert_true(review_range(">1.2.3-alpha <1.2.3-alpha.0").is_empty())
  assert_true(review_range(">1.2.3-0 <1.2.3-0.0").is_empty())
  assert_true(review_range(">1.2.3-alpha.1 <1.2.3-alpha.1.0").is_empty())
  assert_true(review_range(">1.2.3-beta <1.2.3-beta.0").is_empty())
  assert_true(review_range(">2.0.0-alpha <2.0.0-alpha.0").is_empty())
  assert_true(review_range(">0.0.3-alpha <0.0.3-alpha.0").is_empty())
  assert_true(
    !review_range(">1.2.3-alpha <1.2.3-alpha.0").satisfies(
      review_version("1.2.3-alpha.0"),
    ),
  )
}

///|
test "review2-is-empty: (L, L.0) is the only gap -- neighbours are not empty" {
  // Inclusive either end: the endpoint itself is the witness.
  assert_true(!review_range(">=1.2.3-alpha <1.2.3-alpha.0").is_empty())
  assert_true(
    review_range(">=1.2.3-alpha <1.2.3-alpha.0").satisfies(
      review_version("1.2.3-alpha"),
    ),
  )
  assert_true(!review_range(">1.2.3-alpha <=1.2.3-alpha.0").is_empty())
  assert_true(
    review_range(">1.2.3-alpha <=1.2.3-alpha.0").satisfies(
      review_version("1.2.3-alpha.0"),
    ),
  )
  // One more identifier: L.0 itself sits strictly inside.
  assert_true(!review_range(">1.2.3-alpha <1.2.3-alpha.0.0").is_empty())
  assert_true(
    review_range(">1.2.3-alpha <1.2.3-alpha.0.0").satisfies(
      review_version("1.2.3-alpha.0"),
    ),
  )
  assert_true(!review_range(">1.2.3-0 <1.2.3-0.0.0").is_empty())
  assert_true(
    review_range(">1.2.3-0 <1.2.3-0.0.0").satisfies(review_version("1.2.3-0.0")),
  )
  // A union of two empty branches is empty; with a live branch it is not.
  assert_true(
    review_range(">1.2.3-alpha <1.2.3-alpha.0 || >2.0.0-alpha <2.0.0-alpha.0").is_empty(),
  )
  assert_true(
    !review_range(">1.2.3-alpha <1.2.3-alpha.0 || >=1.0.0 <1.0.1").is_empty(),
  )
}

///|
test "review2-intersect: a gap interval intersected with anything stays empty" {
  let gap = review_range(">1.2.3-alpha <1.2.3-alpha.0")
  assert_true(gap.intersect(review_range(">=1.0.0")).is_empty())
  assert_true(gap.intersect(review_range(">=1.2.3-alpha <1.2.3")).is_empty())
  assert_true(gap.intersect(review_range(">=1.2.3-alpha.0 <1.2.3")).is_empty())
  // The neighbouring non-gap interval does intersect: witness alpha.0.
  let live = review_range(">1.2.3-alpha <1.2.3-alpha.0.0")
  let cut = live.intersect(review_range(">=1.2.3-alpha.0 <1.2.3"))
  assert_true(!cut.is_empty())
  assert_true(cut.satisfies(review_version("1.2.3-alpha.0")))
}

///|
test "review2-contains: an empty prerelease interval is contained everywhere" {
  let gap = review_range(">1.2.3-alpha <1.2.3-alpha.0")
  assert_true(review_range("*").contains(gap))
  assert_true(review_range(">1.2.3-alpha <1.2.3-alpha.0.0").contains(gap))
}
