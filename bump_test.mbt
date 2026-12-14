// Blackbox tests for version bumping and validated construction.

///|
fn parse_or_abort(s : String) -> @semver.Version {
  match @semver.parse(s) {
    Ok(v) => v
    Err(e) => abort("parse(\{s}) unexpectedly failed: \{e}")
  }
}

///|
fn must_bump_prerelease(v : @semver.Version, tag : String) -> @semver.Version {
  match v.next_prerelease(tag) {
    Ok(nv) => nv
    Err(e) => abort("next_prerelease(\{v.to_string()}, \{tag}) failed: \{e}")
  }
}

///|
test "bump_major/minor/patch drop suffixes per node-semver inc" {
  assert_eq(parse_or_abort("1.2.3").bump_major().to_string(), "2.0.0")
  assert_eq(parse_or_abort("1.2.3").bump_minor().to_string(), "1.3.0")
  assert_eq(parse_or_abort("1.2.3").bump_patch().to_string(), "1.2.4")
  assert_eq(
    parse_or_abort("1.2.3-rc.1+build.5").bump_major().to_string(),
    "2.0.0",
  )
  assert_eq(
    parse_or_abort("1.2.3-rc.1+build.5").bump_minor().to_string(),
    "1.3.0",
  )
  // patch on a pre-release just drops the suffix (reviewer case)
  assert_eq(
    parse_or_abort("1.2.3-rc.1+build.5").bump_patch().to_string(),
    "1.2.3",
  )
  assert_eq(parse_or_abort("0.0.0").bump_major().to_string(), "1.0.0")
}

///|
test "round5- bump drops the suffix only at zero boundaries" {
  // minor on x.y.0-<pre> and major on x.0.0-<pre> keep the core;
  // every other pre-release still bumps the component.
  assert_eq(parse_or_abort("1.2.0-rc.1").bump_minor().to_string(), "1.2.0")
  assert_eq(parse_or_abort("1.0.0-rc.1").bump_major().to_string(), "1.0.0")
  assert_eq(parse_or_abort("1.0.0-rc.1").bump_minor().to_string(), "1.0.0")
  assert_eq(parse_or_abort("1.0.0-rc.1").bump_patch().to_string(), "1.0.0")
  assert_eq(parse_or_abort("0.1.0-alpha").bump_minor().to_string(), "0.1.0")
  assert_eq(parse_or_abort("0.0.0-alpha").bump_major().to_string(), "0.0.0")
  assert_eq(parse_or_abort("0.0.0-alpha").bump_patch().to_string(), "0.0.0")
  assert_eq(parse_or_abort("0.1.0-alpha").bump_major().to_string(), "1.0.0")
  assert_eq(parse_or_abort("1.2.0-rc.1").bump_major().to_string(), "2.0.0")
}

///|
test "bump_prerelease increments the right-most numeric identifier" {
  assert_eq(
    parse_or_abort("1.2.3-rc.1").bump_prerelease().to_string(),
    "1.2.3-rc.2",
  )
  // no numeric identifier: append 0 (reviewer case)
  assert_eq(
    parse_or_abort("1.2.3-alpha").bump_prerelease().to_string(),
    "1.2.3-alpha.0",
  )
  assert_eq(
    parse_or_abort("1.2.3-alpha.beta").bump_prerelease().to_string(),
    "1.2.3-alpha.beta.0",
  )
  // numeric identifier not in last position still grows
  assert_eq(
    parse_or_abort("1.2.3-alpha.1.beta").bump_prerelease().to_string(),
    "1.2.3-alpha.2.beta",
  )
  assert_eq(parse_or_abort("1.2.3-0").bump_prerelease().to_string(), "1.2.3-1")
  assert_eq(
    parse_or_abort("1.2.3-rc.1+build.9").bump_prerelease().to_string(),
    "1.2.3-rc.2",
  )
}

///|
test "bump_prerelease on a release moves to next patch tagged -0" {
  assert_eq(parse_or_abort("1.2.3").bump_prerelease().to_string(), "1.2.4-0")
  assert_eq(
    parse_or_abort("1.2.3+build.1").bump_prerelease().to_string(),
    "1.2.4-0",
  )
}

///|
test "round6- bump_prerelease skips identifiers at or above MAX_SAFE_INTEGER" {
  // node-semver numberifies only identifiers below
  // Number.MAX_SAFE_INTEGER (9007199254740991); at or above it the
  // identifier stays a string and inc appends 0 instead of
  // incrementing (reviewer case).
  assert_eq(
    parse_or_abort("1.2.3-rc.99999999999999999999")
    .bump_prerelease()
    .to_string(),
    "1.2.3-rc.99999999999999999999.0",
  )
  assert_eq(
    parse_or_abort("1.2.3-rc.9007199254740991").bump_prerelease().to_string(),
    "1.2.3-rc.9007199254740991.0",
  )
  assert_eq(
    parse_or_abort("1.2.3-rc.9007199254740990").bump_prerelease().to_string(),
    "1.2.3-rc.9007199254740991",
  )
  // A skipped huge identifier does not stop the search: the
  // right-most numberified identifier still grows.
  assert_eq(
    parse_or_abort("1.2.3-1.99999999999999999999").bump_prerelease().to_string(),
    "1.2.3-2.99999999999999999999",
  )
  assert_eq(
    parse_or_abort("1.2.3-alpha.99999999999999999999.beta")
    .bump_prerelease()
    .to_string(),
    "1.2.3-alpha.99999999999999999999.beta.0",
  )
  // Same-tag next_prerelease keeps the generic increment.
  assert_eq(
    must_bump_prerelease(parse_or_abort("1.2.3-rc.99999999999999999999"), "rc").to_string(),
    "1.2.3-rc.99999999999999999999.0",
  )
  assert_eq(
    parse_or_abort("1.2.3-rc.9").bump_prerelease().to_string(),
    "1.2.3-rc.10",
  )
  assert_eq(
    parse_or_abort("1.2.3-rc.199").bump_prerelease().to_string(),
    "1.2.3-rc.200",
  )
}

///|
test "next_prerelease grows the same tag and retags otherwise" {
  assert_eq(
    must_bump_prerelease(parse_or_abort("1.2.3-rc.1"), "rc").to_string(),
    "1.2.3-rc.2",
  )
  assert_eq(
    must_bump_prerelease(parse_or_abort("1.2.3-beta.1"), "rc").to_string(),
    "1.2.3-rc.0",
  )
  assert_eq(
    must_bump_prerelease(parse_or_abort("1.2.3"), "rc").to_string(),
    "1.2.4-rc.0",
  )
  assert_eq(
    must_bump_prerelease(parse_or_abort("1.2.3-alpha"), "alpha").to_string(),
    "1.2.3-alpha.0",
  )
}

///|
test "round5- next_prerelease keeps a matching generic increment" {
  // tag is a prefix and the next identifier is numeric: keep the
  // generic increment even when later identifiers are not numeric.
  assert_eq(
    must_bump_prerelease(parse_or_abort("1.2.3-alpha.1.beta"), "alpha").to_string(),
    "1.2.3-alpha.2.beta",
  )
  assert_eq(
    must_bump_prerelease(parse_or_abort("1.2.3-rc.1"), "rc").to_string(),
    "1.2.3-rc.2",
  )
  // multi-part tags: the whole dotted tag must be a prefix.
  assert_eq(
    must_bump_prerelease(parse_or_abort("1.2.3"), "alpha.beta").to_string(),
    "1.2.4-alpha.beta.0",
  )
  assert_eq(
    must_bump_prerelease(parse_or_abort("1.2.3-alpha.beta"), "alpha.beta").to_string(),
    "1.2.3-alpha.beta.0",
  )
}

///|
test "next_prerelease rejects invalid tags" {
  // node-semver rejects a tag whose dotted parts are empty or
  // numeric-with-leading-zero; it accepts multi-part tags like "1.2".
  for tag in ["", "01", "a_b", "a b", "a..b", ".a", "a."] {
    match parse_or_abort("1.2.3").next_prerelease(tag) {
      Ok(v) => abort("tag '\{tag}' should fail but gave \{v.to_string()}")
      Err(_) => ()
    }
  }
  assert_eq(
    must_bump_prerelease(parse_or_abort("1.2.3"), "0").to_string(),
    "1.2.4-0.0",
  )
  assert_eq(
    must_bump_prerelease(parse_or_abort("1.2.3"), "1.2").to_string(),
    "1.2.4-1.2.0",
  )
}

///|
test "with_prerelease and with_build validate identifiers" {
  let v = parse_or_abort("1.2.3")
  let with_pre = match v.with_prerelease(["rc", "1"]) {
    Ok(nv) => nv
    Err(e) => abort("with_prerelease failed: \{e}")
  }
  assert_eq(with_pre.to_string(), "1.2.3-rc.1")
  let cleared = match with_pre.with_prerelease([]) {
    Ok(nv) => nv
    Err(e) => abort("with_prerelease([]) failed: \{e}")
  }
  assert_eq(cleared.to_string(), "1.2.3")
  let with_build = match v.with_build(["001", "exp"]) {
    Ok(nv) => nv
    Err(e) => abort("with_build failed: \{e}")
  }
  assert_eq(with_build.to_string(), "1.2.3+001.exp")
  for ids in [["01"], ["a_b"], [""]] {
    match v.with_prerelease(ids) {
      Ok(nv) => abort("with_prerelease should fail but gave \{nv.to_string()}")
      Err(_) => ()
    }
  }
  match v.with_build(["a b"]) {
    Ok(nv) => abort("with_build should fail but gave \{nv.to_string()}")
    Err(_) => ()
  }
}

///|
test "clear_prerelease and clear_build keep the other suffix" {
  assert_eq(
    parse_or_abort("1.2.3-rc.1+build.5").clear_prerelease().to_string(),
    "1.2.3+build.5",
  )
  assert_eq(
    parse_or_abort("1.2.3-rc.1+build.5").clear_build().to_string(),
    "1.2.3-rc.1",
  )
  assert_eq(parse_or_abort("1.2.3").clear_prerelease().to_string(), "1.2.3")
}

///|
test "bump_build increments build identifiers only" {
  assert_eq(
    parse_or_abort("1.2.3+build.5").bump_build().to_string(),
    "1.2.3+build.6",
  )
  assert_eq(parse_or_abort("1.2.3+exp").bump_build().to_string(), "1.2.3+exp.1")
  assert_eq(parse_or_abort("1.2.3").bump_build().to_string(), "1.2.3+1")
  assert_eq(
    parse_or_abort("1.2.3-rc.1+build.9").bump_build().to_string(),
    "1.2.3-rc.1+build.10",
  )
}

///|
test "eq/ne/le/ge and compare_to agree with compare" {
  let a = parse_or_abort("1.2.3")
  let b = parse_or_abort("1.2.4")
  let c = parse_or_abort("1.2.3+other")
  assert_true(a.eq(c))
  assert_true(a.ne(b))
  assert_true(a.le(b))
  assert_true(a.le(c))
  assert_true(b.ge(a))
  assert_true(a.ge(c))
  assert_true(!a.ge(b))
  assert_eq(a.compare_to(b), -1)
  assert_eq(b.compare_to(a), 1)
  assert_eq(a.compare_to(c), 0)
}

///|
test "is_stable distinguishes releases from pre-releases" {
  assert_true(parse_or_abort("1.2.3").is_stable())
  assert_true(!parse_or_abort("1.2.3-rc.1").is_stable())
  assert_true(parse_or_abort("1.2.3+build.1").is_stable())
}

///|
test "from_parts validates components and identifiers" {
  let v = match @semver.Version::from_parts(1, 2, 3, ["rc", "1"], ["b", "2"]) {
    Ok(v) => v
    Err(e) => abort("from_parts failed: \{e}")
  }
  assert_eq(v.to_string(), "1.2.3-rc.1+b.2")
  let plain = match @semver.Version::from_parts(0, 0, 0, [], []) {
    Ok(v) => v
    Err(e) => abort("from_parts failed: \{e}")
  }
  assert_eq(plain.to_string(), "0.0.0")
  let invalid = [
    (-1, 0, 0, [], []),
    (0, -1, 0, [], []),
    (0, 0, -1, [], []),
    (1000000000, 0, 0, [], []),
  ]
  for i in 0..<invalid.length() {
    let (major, minor, patch, pre, build) = invalid[i]
    match @semver.Version::from_parts(major, minor, patch, pre, build) {
      Ok(v) => abort("from_parts should fail but gave \{v.to_string()}")
      Err(_) => ()
    }
  }
  match @semver.Version::from_parts(1, 0, 0, ["01"], []) {
    Ok(v) => abort("from_parts should fail but gave \{v.to_string()}")
    Err(_) => ()
  }
  match @semver.Version::from_parts(1, 0, 0, [], ["a b"]) {
    Ok(v) => abort("from_parts should fail but gave \{v.to_string()}")
    Err(_) => ()
  }
}

///|
test "sort orders by precedence and leaves the input alone" {
  let versions = [
    parse_or_abort("1.0.0"),
    parse_or_abort("1.0.0-rc.1"),
    parse_or_abort("0.9.9"),
    parse_or_abort("1.0.0+build.2"),
    parse_or_abort("2.0.0-alpha"),
  ]
  let sorted = @semver.Version::sort(versions)
  let rendered : Array[String] = []
  for v in sorted {
    rendered.push(v.to_string())
  }
  assert_eq(rendered, [
    "0.9.9", "1.0.0-rc.1", "1.0.0", "1.0.0+build.2", "2.0.0-alpha",
  ])
  assert_eq(versions[0].to_string(), "1.0.0")
  assert_eq(@semver.Version::sort([]).length(), 0)
}
