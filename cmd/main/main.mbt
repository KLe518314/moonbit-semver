///|
/// Demo and command-line front end for the suncoke/semver library.
///
/// Run with no arguments for the full demo:
///
///   moon run cmd/main
///
/// Or pick one subcommand (extra arguments before the subcommand, such
/// as the Node executable and script path, are ignored):
///
///   moon run cmd/main -- bump 1.2.3 minor
///   moon run cmd/main -- bump 1.2.3-rc.1 prerelease rc
///   moon run cmd/main -- satisfies 1.4.2 "^1.2.0"
///   moon run cmd/main -- range "^1.2.0" intersect ">=1.5.0 <2.0.0"
///   moon run cmd/main -- range "^1.0.0" union "^2.0.0"
///   moon run cmd/main -- range "^1.0.0" empty
///   moon run cmd/main -- range ">=1.0.0 <2.0.0" contains "^1.2.0"
fn main {
  let args = @env.args()
  let mut cmd_at = -1
  for i in 0..<args.length() {
    match args[i] {
      "bump" | "satisfies" | "range" | "demo" | "help" => {
        cmd_at = i
        break
      }
      _ => ()
    }
  }
  if cmd_at < 0 {
    run_demo()
    return
  }
  match args[cmd_at] {
    "bump" => run_bump(args, cmd_at + 1)
    "satisfies" => run_satisfies(args, cmd_at + 1)
    "range" => run_range(args, cmd_at + 1)
    "demo" => run_demo()
    "help" => print_usage()
    _ => print_usage()
  }
}

///|
fn print_usage() -> Unit {
  println("usage:")
  println("  moon run cmd/main [-- demo]                     full demo")
  println(
    "  moon run cmd/main -- bump <version> <major|minor|patch|prerelease> [tag]",
  )
  println("  moon run cmd/main -- satisfies <version> <range>")
  println("  moon run cmd/main -- range <rangeA> intersect|union <rangeB>")
  println("  moon run cmd/main -- range <range> empty")
  println("  moon run cmd/main -- range <rangeA> contains <rangeB>")
}

///|
fn run_bump(args : Array[String], at : Int32) -> Unit {
  if args.length() < at + 2 {
    println("bump needs a version and a kind: major, minor, patch, prerelease")
    print_usage()
    return
  }
  let v = match @lib.parse(args[at]) {
    Ok(v) => v
    Err(e) => {
      println("parse error: \{e}")
      return
    }
  }
  match args[at + 1] {
    "major" => println(v.bump_major().to_string())
    "minor" => println(v.bump_minor().to_string())
    "patch" => println(v.bump_patch().to_string())
    "prerelease" =>
      if args.length() > at + 2 {
        match v.next_prerelease(args[at + 2]) {
          Ok(nv) => println(nv.to_string())
          Err(e) => println("error: \{e}")
        }
      } else {
        println(v.bump_prerelease().to_string())
      }
    kind =>
      println("unknown bump kind '\{kind}': major, minor, patch, prerelease")
  }
}

///|
fn run_satisfies(args : Array[String], at : Int32) -> Unit {
  if args.length() < at + 2 {
    println("satisfies needs a version and a range")
    print_usage()
    return
  }
  match @lib.check(args[at], args[at + 1]) {
    Ok(b) => println("\{args[at]} satisfies '\{args[at + 1]}': \{b}")
    Err(e) => println("error: \{e}")
  }
}

///|
fn run_range(args : Array[String], at : Int32) -> Unit {
  if args.length() < at + 2 {
    println("range needs a range and an operation")
    print_usage()
    return
  }
  let first = match @lib.Range::parse(args[at]) {
    Ok(r) => r
    Err(e) => {
      println("range parse error: \{e}")
      return
    }
  }
  match args[at + 1] {
    "empty" => println("is_empty: \{first.is_empty()}")
    "intersect" | "union" | "contains" => {
      if args.length() < at + 3 {
        println("range '\{args[at + 1]}' needs a second range")
        print_usage()
        return
      }
      let second = match @lib.Range::parse(args[at + 2]) {
        Ok(r) => r
        Err(e) => {
          println("range parse error: \{e}")
          return
        }
      }
      match args[at + 1] {
        "intersect" => {
          let merged = first.intersect(second)
          println("intersect: \{merged.to_string()}")
          println("is_empty: \{merged.is_empty()}")
        }
        "union" => println("union: \{first.union(second).to_string()}")
        "contains" => println("contains: \{first.contains(second)}")
        _ => print_usage()
      }
    }
    op =>
      println(
        "unknown range operation '\{op}': intersect, union, empty, contains",
      )
  }
}

///|
fn run_demo() -> Unit {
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
  println("== bump ==")
  show_bump("1.2.3", "minor")
  show_bump("1.2.3-rc.1", "prerelease")
  show_bump("1.2.3", "prerelease")
  let tagged = match unwrap_parse("1.2.3-beta.1").next_prerelease("rc") {
    Ok(v) => v.to_string()
    Err(e) => abort("next_prerelease failed: \{e}")
  }
  println("1.2.3-beta.1 next rc: \{tagged}")
  println("== range algebra ==")
  let left = match @lib.Range::parse(">=1.2.3-alpha <2.0.0") {
    Ok(r) => r
    Err(e) => abort("range parse failed: \{e}")
  }
  let right = match @lib.Range::parse(">=1.0.0 <2.0.0") {
    Ok(r) => r
    Err(e) => abort("range parse failed: \{e}")
  }
  let merged = left.intersect(right)
  println("intersect: \{merged.to_string()}")
  println(
    "  1.2.3-beta satisfies intersect: \{merged.satisfies(unwrap_parse("1.2.3-beta"))}",
  )
  println(
    "  1.2.3 satisfies intersect: \{merged.satisfies(unwrap_parse("1.2.3"))}",
  )
  let caret_one = match @lib.Range::parse("^1.0.0") {
    Ok(r) => r
    Err(e) => abort("range parse failed: \{e}")
  }
  let caret_two = match @lib.Range::parse("^2.0.0") {
    Ok(r) => r
    Err(e) => abort("range parse failed: \{e}")
  }
  let disjoint = caret_one.intersect(caret_two)
  println("disjoint intersect is_empty: \{disjoint.is_empty()}")
  let joined = caret_one.union(caret_two)
  println("union: \{joined.to_string()}")
  println("== sort & min satisfying ==")
  let sorted = @lib.Version::sort(versions)
  let mut rendered_versions = ""
  for v in sorted {
    if rendered_versions.length() > 0 {
      rendered_versions = rendered_versions + ", "
    }
    rendered_versions = rendered_versions + v.to_string()
  }
  println("sorted: \{rendered_versions}")
  match @lib.min_satisfying(versions, range) {
    Some(v) => println("lowest match: \{v.to_string()}")
    None => println("no match")
  }
}

///|
fn show_bump(version : String, kind : String) -> Unit {
  let v = unwrap_parse(version)
  let bumped = match kind {
    "major" => v.bump_major()
    "minor" => v.bump_minor()
    "patch" => v.bump_patch()
    "prerelease" => v.bump_prerelease()
    _ => abort("unknown bump kind: \{kind}")
  }
  println("\{version} bump \{kind}: \{bumped.to_string()}")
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
