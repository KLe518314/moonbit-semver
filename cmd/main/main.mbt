///|
/// Demo for the suncoke/semver library.
/// Run with `moon run cmd/main` from the project root.
fn main {
  println("== parse & precedence ==")
  let a = unwrap_parse("1.0.0-beta.11")
  let b = unwrap_parse("1.0.0-rc.1")
  println("\{a.to_string()} < \{b.to_string()} : \{@lib.compare(a, b) < 0}")
  let c = unwrap_parse("1.0.0")
  println("\{b.to_string()} < \{c.to_string()} : \{@lib.compare(b, c) < 0}")
  println("== range checks ==")
  show_check("1.4.2", "^1.2.0")
  show_check("2.0.0", "^1.2.0")
  show_check("1.2.3-beta", "^1.2.0")
  show_check("1.2.3-beta", ">=1.2.3-alpha")
  show_check("2.3.9", "1.2 - 2.3")
  println("== max satisfying ^1.0.0 ==")
  let versions = [
    unwrap_parse("1.2.3"),
    unwrap_parse("1.4.0"),
    unwrap_parse("1.5.0-beta"),
    unwrap_parse("2.0.0"),
  ]
  let range = match @lib.Range::parse("^1.0.0") {
    Ok(r) => r
    Err(e) => abort("range parse failed: \{e}")
  }
  match @lib.max_satisfying(versions, range) {
    Some(v) => println("best match: \{v.to_string()}")
    None => println("no match")
  }
  println("== errors carry the offending input ==")
  match @lib.parse("1.02.3") {
    Ok(v) => println("unexpectedly parsed: \{v.to_string()}")
    Err(e) => println("parse error: \{e}")
  }
  println("== range rendering ==")
  let rendered = match @lib.Range::parse("^1.2.0 || ~2.3.0") {
    Ok(r) => r
    Err(e) => abort("range parse failed: \{e}")
  }
  println("canonical: \{rendered.to_string()}")
  show_check("2.3.5", rendered.to_string())
}

///|
fn unwrap_parse(s : String) -> @lib.Version {
  match @lib.parse(s) {
    Ok(v) => v
    Err(e) => abort("parse(\{s}) failed: \{e}")
  }
}

///|
fn show_check(version : String, range : String) -> Unit {
  match @lib.check(version, range) {
    Ok(b) => println("\{version} satisfies '\{range}': \{b}")
    Err(e) => println("check(\{version}, \{range}) error: \{e}")
  }
}
