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
test "compare_numeric_strings avoids overflow" {
  assert_eq(compare_numeric_strings("2", "11"), -1)
  assert_eq(compare_numeric_strings("11", "2"), 1)
  assert_eq(compare_numeric_strings("10", "10"), 0)
  // Far beyond Int64 range: compared by length, then lexicographically.
  assert_eq(
    compare_numeric_strings("99999999999999999999", "100000000000000000000"),
    -1,
  )
  assert_eq(
    compare_numeric_strings(
      "123456789012345678901234567890", "123456789012345678901234567891",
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
