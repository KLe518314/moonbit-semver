// Whitebox tests: internal helpers of the package.

///|
test "is_all_digits" {
  assert_true(is_all_digits("123"))
  assert_true(is_all_digits("0"))
  assert_true(!is_all_digits(""))
  assert_true(!is_all_digits("12a"))
  assert_true(!is_all_digits("1.2"))
}

///|
test "round7- compare_numeric_strings is exact beyond 2^53" {
  assert_eq(compare_numeric_strings("2", "11"), -1)
  assert_eq(compare_numeric_strings("11", "2"), 1)
  assert_eq(compare_numeric_strings("10", "10"), 0)
  assert_eq(compare_numeric_strings("0", "0"), 0)
  assert_eq(compare_numeric_strings("0", "1"), -1)
  // SemVer 2.0.0 item 11.4.1: numeric identifiers compare by
  // exact integer value, however long they are. These pairs
  // collapse to one IEEE-754 double (node-semver judges them
  // equal); here the smaller number must judge smaller.
  assert_eq(compare_numeric_strings("9007199254740992", "9007199254740993"), -1)
  assert_eq(compare_numeric_strings("9007199254740993", "9007199254740992"), 1)
  assert_eq(compare_numeric_strings("9007199254740993", "9007199254740994"), -1)
  assert_eq(
    compare_numeric_strings("99999999999999999999", "100000000000000000000"),
    -1,
  )
  assert_eq(
    compare_numeric_strings("100000000000000000000", "99999999999999999999"),
    1,
  )
  assert_eq(
    compare_numeric_strings(
      "123456789012345678901234567890", "123456789012345678901234567891",
    ),
    -1,
  )
  assert_eq(
    compare_numeric_strings(
      "123456789012345678901234567890", "123456789012345678901234567890",
    ),
    0,
  )
  assert_eq(compare_numeric_strings("99999999999999999999", "2"), 1)
  assert_eq(compare_numeric_strings("2", "99999999999999999999"), -1)
  // Length decides before lexicographic order, and a long run of
  // nines still loses to the next power of ten.
  assert_eq(
    compare_numeric_strings(
      "999999999999999999999999999", "1000000000000000000000000000",
    ),
    -1,
  )
}

///|
test "compare_prerelease edge cases" {
  assert_eq(compare_prerelease([], []), 0)
  assert_true(compare_prerelease([], ["alpha"]) > 0)
  assert_true(compare_prerelease(["alpha"], []) < 0)
  // Numeric identifiers rank below alphanumeric ones.
  assert_true(compare_prerelease(["1"], ["alpha"]) < 0)
  assert_true(compare_prerelease(["alpha"], ["1"]) > 0)
  // Shorter list is smaller when it is a prefix of the longer one.
  assert_true(compare_prerelease(["alpha"], ["alpha", "1"]) < 0)
}

///|
test "index_of_char" {
  assert_eq(index_of_char("a-b", '-'), Some(1))
  assert_eq(index_of_char("abc", '-'), None)
  assert_eq(index_of_char("", '-'), None)
}

///|
test "valid_id_list rules" {
  assert_true(valid_id_list("alpha.1", true) is Some(_))
  // Numeric identifiers with a leading zero are rejected for
  // pre-release lists (item 9) but allowed for build lists (item 10).
  assert_true(valid_id_list("01", true) is None)
  assert_true(valid_id_list("01", false) is Some(_))
  assert_true(valid_id_list("", true) is None)
  assert_true(valid_id_list("a..b", true) is None)
  assert_true(valid_id_list("a_b", true) is None)
}

///|
test "parse_component wildcards and numbers" {
  assert_eq(parse_component("x"), Ok(None))
  assert_eq(parse_component("*"), Ok(None))
  assert_eq(parse_component("12"), Ok(Some(12)))
  // Leading zeroes are rejected by the core-number rule.
  assert_true(parse_component("01") is Err(_))
  assert_true(parse_component("1.2") is Err(_))
}
