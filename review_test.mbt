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
test "review2-contains: empty prerelease interval follows node subset" {
  // Corrected in round 3: node-semver subset() does not recognise
  // the (L, L.0) gap as a null set, so `*` does not contain it;
  // a wider pre-release interval of the same core does.
  let gap = review_range(">1.2.3-alpha <1.2.3-alpha.0")
  assert_true(!review_range("*").contains(gap))
  assert_true(review_range(">1.2.3-alpha <1.2.3-alpha.0.0").contains(gap))
}

///|
test "review3-operator-wildcard: >* and <* are empty, the rest are *" {
  // node-semver expands `>*` / `<*` (and `>x` / `<X`) to `<0.0.0-0`;
  // the old code treated `>*` as any release version.
  for r_str in [">*", "<*", ">x", "<X", "> *"] {
    let r = review_range(r_str)
    assert_true(r.is_empty())
    assert_true(!r.satisfies(review_version("0.0.0")))
    assert_true(!r.satisfies(review_version("1.2.3")))
    assert_true(!r.satisfies(review_version("2.0.0-alpha")))
    match @semver.max_satisfying([review_version("1.2.3")], r) {
      Some(_) => abort("max_satisfying \{r_str} should be None")
      None => ()
    }
    match @semver.min_satisfying([review_version("1.2.3")], r) {
      Some(_) => abort("min_satisfying \{r_str} should be None")
      None => ()
    }
  }
  for r_str in [">=*", "<=*", "=*", "^*", "~*", ">=x", "<=X"] {
    let r = review_range(r_str)
    assert_true(!r.is_empty())
    assert_true(r.satisfies(review_version("1.2.3")))
    assert_true(!r.satisfies(review_version("1.2.3-alpha")))
  }
}

///|
test "review3-caret-upper-bound: ^1.2.3 is >=1.2.3 <2.0.0-0" {
  // The reviewer's example: with the old `<2.0.0` upper bound, the
  // `>=2.0.0-alpha` comparator admitted 2.0.0-alpha through the
  // pre-release rule and the combined constraint wrongly matched.
  assert_eq(review_range("^1.2.3").to_string(), ">=1.2.3 <2.0.0-0")
  let combined = review_range("^1.2.3 >=2.0.0-alpha")
  assert_true(combined.is_empty())
  assert_true(!combined.satisfies(review_version("2.0.0-alpha")))
  assert_true(
    review_range("^1.2.3").intersect(review_range(">=2.0.0-alpha")).is_empty(),
  )
  assert_true(review_range("^0.2.3 >=0.3.0-alpha").is_empty())
  assert_true(review_range("^0.0.3 >=0.0.4-alpha").is_empty())
  assert_true(!review_range("^1.2.3").satisfies(review_version("2.0.0-alpha")))
  assert_true(review_range("^1.2.3").satisfies(review_version("1.9.9")))
}

///|
test "review3-generated-upper-bounds: tilde, x-range, partial, hyphen use -0" {
  assert_eq(review_range("~1.2.3").to_string(), ">=1.2.3 <1.3.0-0")
  assert_eq(review_range("1.2.x").to_string(), ">=1.2.0 <1.3.0-0")
  assert_eq(review_range("1.2.3 - 2.3").to_string(), ">=1.2.3 <2.4.0-0")
  assert_true(review_range("~1.2.3 >=1.3.0-alpha").is_empty())
  assert_true(review_range("1.2.x >=1.3.0-alpha").is_empty())
  assert_true(review_range("1.x >=2.0.0-alpha").is_empty())
  assert_true(review_range("<=1.2.x >=1.3.0-alpha").is_empty())
  assert_true(review_range("<1.2.x >=1.2.0-alpha").is_empty())
  assert_true(
    review_range("1.2.3 - 2.3")
    .intersect(review_range(">=2.4.0-alpha"))
    .is_empty(),
  )
  assert_true(!review_range("~1.2.3").satisfies(review_version("1.3.0-alpha")))
  assert_true(review_range("~1.2.3").satisfies(review_version("1.2.9")))
}

///|
test "review3-contains: empty sub-range follows node subset exactly" {
  let gap = review_range(">1.2.3-alpha <1.2.3-alpha.0")
  // Not recognised as null by node: not contained in `*`.
  assert_true(!review_range("*").contains(gap))
  assert_true(!review_range("*").contains(review_range(">*")))
  assert_true(!review_range("*").contains(review_range("<*")))
  assert_true(!review_range("*").contains(review_range("<0.0.0-0")))
  // Identical empty ranges, and recognised null sets, are contained.
  assert_true(gap.contains(gap))
  assert_true(review_range(">*").contains(review_range("<*")))
  assert_true(review_range("*").contains(review_range(">2.0.0 <1.0.0")))
  assert_true(review_range("*").contains(review_range("=1.2.3 =1.2.4")))
  // Null sets inside a union are ignored; the gap set is not.
  assert_true(review_range("^1.2.3").contains(review_range(">* || ^1.2.3")))
  assert_true(
    !review_range("^1.2.3").contains(
      review_range(">1.2.3-alpha <1.2.3-alpha.0 || ^1.2.3"),
    ),
  )
}

///|
test "review3-contains: pinned pre-release follows node subset" {
  // node subset() checks the pin against each dom comparator as a
  // range of its own, so `=1.2.3-beta` is not a subset of
  // `>=1.2.3-alpha <1.2.3` even though it satisfies that range.
  assert_true(
    !review_range(">=1.2.3-alpha <1.2.3").contains(review_range("=1.2.3-beta")),
  )
  assert_true(
    review_range(">=1.2.3-alpha").contains(review_range("=1.2.3-beta")),
  )
}

///|
test "review3-tilde-gt: ~> is the tilde operator (node-semver ~>?)" {
  // Expansions verified against node-semver 7.8.6 validRange().
  assert_eq(review_range("~>1.2.3").to_string(), ">=1.2.3 <1.3.0-0")
  assert_eq(review_range("~>1.2").to_string(), ">=1.2.0 <1.3.0-0")
  assert_eq(review_range("~>1").to_string(), ">=1.0.0 <2.0.0-0")
  assert_eq(review_range("~> 1.2.3").to_string(), ">=1.2.3 <1.3.0-0")
  assert_eq(review_range("~>1.2.x").to_string(), ">=1.2.0 <1.3.0-0")
  assert_eq(review_range("~>*").to_string(), "*")
  assert_eq(review_range("~>x").to_string(), "*")
  assert_eq(
    review_range("~>1.2.3-beta.2").to_string(),
    ">=1.2.3-beta.2 <1.3.0-0",
  )
  assert_eq(review_range("~>v1.2.3").to_string(), ">=1.2.3 <1.3.0-0")
  assert_eq(review_range("~>=1.2.3").to_string(), ">=1.2.3 <1.3.0-0")
  assert_eq(review_range("~> =1.2.3").to_string(), ">=1.2.3 <1.3.0-0")
  assert_eq(review_range("~ >1.2.3").to_string(), ">=1.2.3 <1.3.0-0")
  assert_eq(review_range("~ > 1.2.3").to_string(), ">=1.2.3 <1.3.0-0")
  assert_true(review_range("~>1.2.3").satisfies(review_version("1.2.9")))
  assert_true(!review_range("~>1.2.3").satisfies(review_version("1.3.0")))
  assert_true(!review_range("~>1.2.3").satisfies(review_version("1.2.2")))
  review_reject("~>")
  review_reject("~>>1.2.3")
  review_reject("~> = 1.2.3")
  review_reject("~>1.x-alpha")
  review_reject("~>1.2.3+")
  review_reject("^>1.2.3")
}

///|
test "review3-adjacent-parse-forms: node-legal spellings stay legal" {
  assert_eq(review_range("=v1.2.3").to_string(), "=1.2.3")
  assert_eq(review_range("v1.2.x").to_string(), ">=1.2.0 <1.3.0-0")
  assert_eq(review_range("1.2.3||2.0.0").to_string(), "=1.2.3 || =2.0.0")
  assert_eq(review_range("  >=1.2.3  ").to_string(), ">=1.2.3")
  assert_eq(
    review_range("^1.2.3-beta.2").to_string(),
    ">=1.2.3-beta.2 <2.0.0-0",
  )
  assert_eq(review_range("1.2.3+build").to_string(), "=1.2.3")
  assert_eq(review_range(">=1.2.3+build").to_string(), ">=1.2.3")
  assert_eq(review_range("1.2 - 2.3").to_string(), ">=1.2.0 <2.4.0-0")
  assert_eq(review_range("1.2.3 - 2").to_string(), ">=1.2.3 <3.0.0-0")
  assert_eq(review_range("1 - 2.3.4").to_string(), ">=1.0.0 <=2.3.4")
}

///|
test "review4-prefix-junk: [v=]* prefix after ~/^, partials everywhere" {
  // node-semver XRANGEPLAIN prefix is [v=\s]*: tilde/caret accept any
  // run of v/= before even a full version.
  assert_eq(review_range("~vv1.2.3").to_string(), ">=1.2.3 <1.3.0-0")
  assert_eq(review_range("^vv1.2.3").to_string(), ">=1.2.3 <2.0.0-0")
  assert_eq(review_range("~v=1.2.3").to_string(), ">=1.2.3 <1.3.0-0")
  assert_eq(review_range("~>=vv1.2.3").to_string(), ">=1.2.3 <1.3.0-0")
  assert_eq(review_range("^=v=1.2.3").to_string(), ">=1.2.3 <2.0.0-0")
  // Partial versions accept the same prefix under every operator.
  assert_eq(review_range("vv1.2").to_string(), ">=1.2.0 <1.3.0-0")
  assert_eq(review_range("==1.2").to_string(), ">=1.2.0 <1.3.0-0")
  assert_eq(review_range(">=vv1.2").to_string(), ">=1.2.0")
  assert_eq(review_range(">v=1.2").to_string(), ">=1.3.0")
  assert_eq(review_range("=vv*").to_string(), "*")
  assert_eq(review_range("vv1.2 - vv2.3").to_string(), ">=1.2.0 <2.4.0-0")
  // A full version outside ~/^ is strict: at most one leading v.
  review_reject("vv1.2.3")
  review_reject("v=1.2.3")
  review_reject("==1.2.3")
  review_reject(">=vv1.2.3")
  review_reject(">v=1.2.3")
  review_reject("vv1.2.3 - 2.3.4")
  review_reject("=1.2.3 - 2.3.4")
  review_reject("~V1.2.3")
}

///|
test "review4-digit-after-wildcard: ignored under ~/^ and hyphen only" {
  assert_eq(review_range("~1.*.3").to_string(), ">=1.0.0 <2.0.0-0")
  assert_eq(review_range("^1.*.3").to_string(), ">=1.0.0 <2.0.0-0")
  assert_eq(review_range("~>1.x.3").to_string(), ">=1.0.0 <2.0.0-0")
  assert_eq(review_range("~*.2.3").to_string(), "*")
  assert_eq(review_range("~1.*.3-alpha").to_string(), ">=1.0.0 <2.0.0-0")
  assert_eq(review_range("1.*.3 - 2.3").to_string(), ">=1.0.0 <2.4.0-0")
  assert_eq(review_range("1.2 - 2.*.3").to_string(), ">=1.2.0 <3.0.0-0")
  // Plain and >/<-class comparators still reject it.
  review_reject("1.*.3")
  review_reject("=1.*.3")
  review_reject(">1.*.3")
  review_reject(">=1.*.3")
  review_reject("<1.*.3")
  review_reject("<=1.*.3")
  review_reject("*.2.3")
  // The ignored component must still be well formed, and a
  // pre-release still needs all three core components written out.
  review_reject("~1.*.03")
  review_reject("~1.*.abc")
  review_reject("~1.x-alpha")
  review_reject("~*.3-alpha")
  review_reject("1.2-alpha")
}

///|
test "review4-lone-eq: space-separated = joins only after ~ and ^" {
  assert_eq(review_range("~ = 1.2.3").to_string(), ">=1.2.3 <1.3.0-0")
  assert_eq(review_range("^ = 1.2.3").to_string(), ">=1.2.3 <2.0.0-0")
  assert_eq(review_range("~= 1.2.3").to_string(), ">=1.2.3 <1.3.0-0")
  assert_eq(review_range("^= 1.2.3").to_string(), ">=1.2.3 <2.0.0-0")
  assert_eq(review_range("~>= 1.2.3").to_string(), ">=1.2.3 <1.3.0-0")
  assert_eq(review_range("> =1.2.3").to_string(), ">=1.2.3")
  assert_eq(review_range("= =1.2").to_string(), ">=1.2.0 <1.3.0-0")
  review_reject("> = 1.2.3")
  review_reject("< = 1.2.3")
  review_reject(">= = 1.2.3")
  review_reject("<= = 1.2.3")
  review_reject("= = 1.2.3")
  review_reject("= =1.2.3")
  review_reject("~> = 1.2.3")
  review_reject("~ = = 1.2.3")
  review_reject("~= = 1.2.3")
  review_reject("~== 1.2.3")
  review_reject("~v 1.2.3")
}

///|
test "round4-any-absorbs-union: * || =2.0.0-alpha excludes the pre-release" {
  // node-semver's parser normalises an ANY branch absorbing the
  // whole union: `* || =2.0.0-alpha` is plain `*`, so the
  // pre-release is not admitted through the second branch.
  let r = review_range("* || =2.0.0-alpha")
  assert_eq(r.to_string(), "*")
  assert_true(!r.satisfies(review_version("2.0.0-alpha")))
  assert_true(!r.satisfies(review_version("2.0.0-alpha.1")))
  assert_true(!r.satisfies(review_version("3.0.0-alpha")))
  assert_true(r.satisfies(review_version("1.0.0")))
  assert_true(r.satisfies(review_version("2.0.0")))
  assert_true(!r.is_empty())
  // Same absorption for every ANY spelling, either side.
  for
    s in [
      ">=0.0.0 || =2.0.0-alpha", "=2.0.0-alpha || *", "x || =2.0.0-alpha", "=* || =2.0.0-alpha",
      "^* || =2.0.0-alpha", "~* || =2.0.0-alpha", "* || >=2.0.0-alpha", "|| =2.0.0-alpha",
      "* ||",
    ] {
    let u = review_range(s)
    assert_eq(u.to_string(), "*")
    assert_true(!u.satisfies(review_version("2.0.0-alpha")))
  }
  // The programmatic union normalises the same way.
  let joined = review_range("*").union(review_range("=2.0.0-alpha"))
  assert_eq(joined.to_string(), "*")
  assert_true(!joined.satisfies(review_version("2.0.0-alpha")))
}

///|
test "round4-union-prerelease-per-branch: non-ANY branches keep admission" {
  // Without an ANY branch, each branch admits pre-releases
  // independently, exactly as node-semver.
  let r = review_range("^1.0.0 || =2.0.0-alpha")
  assert_true(r.satisfies(review_version("2.0.0-alpha")))
  assert_true(!r.satisfies(review_version("2.0.0-alpha.1")))
  assert_true(!r.satisfies(review_version("2.0.0-beta")))
  assert_true(r.satisfies(review_version("1.5.0")))
  assert_true(!r.satisfies(review_version("2.0.0")))
  let g = review_range(">=1.0.0 || =2.0.0-alpha")
  assert_true(g.satisfies(review_version("2.0.0-alpha")))
  assert_true(!g.satisfies(review_version("2.0.0-alpha.1")))
  assert_true(g.satisfies(review_version("2.0.0")))
  // A null branch is dropped, not absorbing.
  let n = review_range(">* || =2.0.0-alpha")
  assert_eq(n.to_string(), "=2.0.0-alpha")
  assert_true(n.satisfies(review_version("2.0.0-alpha")))
  assert_true(!n.satisfies(review_version("1.0.0")))
  // >=0.0.0-0 is not ANY: it admits its own core's pre-releases.
  let z = review_range(">=0.0.0-0 || =2.0.0-alpha")
  assert_true(z.satisfies(review_version("2.0.0-alpha")))
  assert_true(z.satisfies(review_version("0.0.0-0")))
}

///|
test "round4-wildcard-after-wildcard: 1.x.x and friends are legal" {
  assert_eq(review_range("1.x.x").to_string(), ">=1.0.0 <2.0.0-0")
  assert_eq(review_range("1.*.*").to_string(), ">=1.0.0 <2.0.0-0")
  assert_eq(review_range("1.X.X").to_string(), ">=1.0.0 <2.0.0-0")
  assert_eq(review_range("x.x.x").to_string(), "*")
  assert_eq(review_range("*.x").to_string(), "*")
  assert_eq(review_range("*.x.x").to_string(), "*")
  assert_eq(review_range(">1.x.x").to_string(), ">=2.0.0")
  assert_eq(review_range(">=1.x.x").to_string(), ">=1.0.0")
  assert_eq(review_range("<1.x.x").to_string(), "<1.0.0-0")
  assert_eq(review_range("<=1.x.x").to_string(), "<2.0.0-0")
  assert_eq(review_range("=1.x.x").to_string(), ">=1.0.0 <2.0.0-0")
  assert_eq(review_range("^1.x.x").to_string(), ">=1.0.0 <2.0.0-0")
  assert_eq(review_range("~1.x.x").to_string(), ">=1.0.0 <2.0.0-0")
  assert_eq(review_range(">x.x.x").to_string(), "<0.0.0-0")
  assert_eq(review_range("1.x.x-alpha").to_string(), ">=1.0.0 <2.0.0-0")
  assert_eq(review_range("1.x.x - 2.x.x").to_string(), ">=1.0.0 <3.0.0-0")
  assert_true(review_range("1.x.x").satisfies(review_version("1.5.0")))
  assert_true(!review_range("1.x.x").satisfies(review_version("2.0.0")))
  assert_true(!review_range("1.x.x").satisfies(review_version("1.5.0-alpha")))
  // A digit after a wildcard, a fourth component, and a leading
  // zero are still rejected, exactly as node-semver rejects them.
  review_reject("1.x.3")
  review_reject("x.2.3")
  review_reject("1.2.x.x")
  review_reject("1.x.x.x")
  review_reject("01.x.x")
  review_reject("1.x.03")
}
