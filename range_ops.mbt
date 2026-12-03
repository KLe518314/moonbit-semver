// Range algebra: intersection, union, emptiness, containment, and
// minimum satisfying version.
//
// A range is a union of comparator sets; each set is an AND of
// primitive comparators. Intersection is computed by merging the
// effective interval of each pair of sets, and union is just the
// concatenation of the two set lists.
//
// The subtle part is node-semver's pre-release admission rule: a
// pre-release version is admitted by a set only when some comparator
// in that set names a pre-release with the same major.minor.patch.
// When two sets are merged, a bound that names a pre-release of a core
// admitted by only one side is therefore collapsed to the release of
// that core (`>=1.2.3-alpha` becomes `>=1.2.3`, `<=1.2.3-beta` becomes
// `<1.2.3`): the release bound admits exactly the same release
// versions, but no longer admits the pre-releases the other side
// rejects. Without this step the merged range would over-admit
// pre-releases. An `=1.2.3-beta` comparator whose core is not admitted
// by both sides collapses to contradictory bounds, which correctly
// marks the pair as empty.

///|
/// One end of an interval: a version plus whether the end itself is
/// included (`>=` / `<=`) or excluded (`>` / `<`).
priv struct Bound {
  version : Version
  inclusive : Bool
}

///|
/// The effective interval of one comparator set. A missing end means
/// the set is unbounded on that side.
priv struct Interval {
  lower : Bound?
  upper : Bound?
}

///|
/// The stricter (greater) of two lower bounds. On equal versions the
/// exclusive bound wins, because it admits fewer versions.
fn max_lower(a : Bound?, b : Bound?) -> Bound? {
  match (a, b) {
    (None, _) => b
    (_, None) => a
    (Some(x), Some(y)) => {
      let ord = compare(x.version, y.version)
      if ord > 0 {
        Some(x)
      } else if ord < 0 {
        Some(y)
      } else if x.inclusive == y.inclusive {
        Some(x)
      } else if x.inclusive {
        Some(y)
      } else {
        Some(x)
      }
    }
  }
}

///|
/// The stricter (smaller) of two upper bounds. On equal versions the
/// exclusive bound wins, because it admits fewer versions.
fn min_upper(a : Bound?, b : Bound?) -> Bound? {
  match (a, b) {
    (None, _) => b
    (_, None) => a
    (Some(x), Some(y)) => {
      let ord = compare(x.version, y.version)
      if ord < 0 {
        Some(x)
      } else if ord > 0 {
        Some(y)
      } else if x.inclusive == y.inclusive {
        Some(x)
      } else if x.inclusive {
        Some(y)
      } else {
        Some(x)
      }
    }
  }
}

///|
/// The effective interval of one comparator set. An `=v` comparator
/// contributes both a lower and an upper bound at `v`; a set with no
/// comparators is unbounded on both sides.
fn set_interval(set : Array[Comparator]) -> Interval {
  let mut lower : Bound? = None
  let mut upper : Bound? = None
  for c in set {
    match c.op {
      OpEq => {
        lower = max_lower(
          lower,
          Some(Bound::{ version: c.version, inclusive: true, }),
        )
        upper = min_upper(
          upper,
          Some(Bound::{ version: c.version, inclusive: true, }),
        )
      }
      OpGt =>
        lower = max_lower(
          lower,
          Some(Bound::{ version: c.version, inclusive: false, }),
        )
      OpGte =>
        lower = max_lower(
          lower,
          Some(Bound::{ version: c.version, inclusive: true, }),
        )
      OpLt =>
        upper = min_upper(
          upper,
          Some(Bound::{ version: c.version, inclusive: false, }),
        )
      OpLte =>
        upper = min_upper(
          upper,
          Some(Bound::{ version: c.version, inclusive: true, }),
        )
    }
  }
  Interval::{ lower, upper, }
}

///|
/// Whether an interval admits no version at all: its lower bound lies
/// strictly above its upper bound, or both ends sit on the same
/// version with at least one end exclusive.
fn interval_contradictory(iv : Interval) -> Bool {
  match (iv.lower, iv.upper) {
    (Some(lo), Some(hi)) => {
      let ord = compare(lo.version, hi.version)
      ord > 0 || (ord == 0 && !(lo.inclusive && hi.inclusive))
    }
    _ => false
  }
}

///|
/// Whether the `(major, minor, patch)` core is in a core list.
fn core_in_list(
  cores : Array[(Int32, Int32, Int32)],
  major : Int32,
  minor : Int32,
  patch : Int32,
) -> Bool {
  for core in cores {
    let (a, b, c) = core
    if a == major && b == minor && c == patch {
      return true
    }
  }
  false
}

///|
/// The cores a comparator set admits pre-releases of: every
/// major.minor.patch tuple named by a comparator that carries a
/// pre-release suffix. A set with no such comparator admits no
/// pre-release at all.
fn admitted_cores(set : Array[Comparator]) -> Array[(Int32, Int32, Int32)] {
  let cores : Array[(Int32, Int32, Int32)] = []
  for c in set {
    if c.version.prerelease.length() > 0 {
      let core = (c.version.major, c.version.minor, c.version.patch)
      if !core_in_list(cores, c.version.major, c.version.minor, c.version.patch) {
        cores.push(core)
      }
    }
  }
  cores
}

///|
/// Collapse a bound that names a pre-release of a core the merged
/// range must not admit. The release form of the bound admits exactly
/// the same release versions: a lower bound becomes `>=<core>` and an
/// upper bound becomes `<<core>`. Bounds that name no pre-release, or
/// whose core is admitted, are kept as they are.
fn sanitize_bound(
  b : Bound,
  is_lower : Bool,
  admitted : Array[(Int32, Int32, Int32)],
) -> Bound {
  if b.version.prerelease.length() == 0 {
    return b
  }
  if core_in_list(admitted, b.version.major, b.version.minor, b.version.patch) {
    return b
  }
  let release = ver(b.version.major, b.version.minor, b.version.patch)
  if is_lower {
    Bound::{ version: release, inclusive: true, }
  } else {
    Bound::{ version: release, inclusive: false, }
  }
}

///|
/// Merge one pair of comparator sets into the comparator set of their
/// intersection, or `None` when the pair admits nothing. The merged
/// bounds are the stricter of the two sides on each end, with
/// pre-release bounds collapsed as described above whenever the bound's
/// core is admitted by only one side.
fn merge_pair(
  a : Array[Comparator],
  b : Array[Comparator],
) -> Array[Comparator]? {
  let admitted_a = admitted_cores(a)
  let admitted_b = admitted_cores(b)
  let admitted : Array[(Int32, Int32, Int32)] = []
  for core in admitted_a {
    let (x, y, z) = core
    if core_in_list(admitted_b, x, y, z) {
      admitted.push(core)
    }
  }
  let iv_a = set_interval(a)
  let iv_b = set_interval(b)
  let raw_lower = max_lower(iv_a.lower, iv_b.lower)
  let raw_upper = min_upper(iv_a.upper, iv_b.upper)
  let lower = match raw_lower {
    Some(bound) => Some(sanitize_bound(bound, true, admitted))
    None => None
  }
  let upper = match raw_upper {
    Some(bound) => Some(sanitize_bound(bound, false, admitted))
    None => None
  }
  if interval_contradictory(Interval::{ lower, upper, }) {
    return None
  }
  let out : Array[Comparator] = []
  match lower {
    Some(bound) =>
      if bound.inclusive {
        out.push(cmp(OpGte, bound.version))
      } else {
        out.push(cmp(OpGt, bound.version))
      }
    None => ()
  }
  match upper {
    Some(bound) =>
      if bound.inclusive {
        out.push(cmp(OpLte, bound.version))
      } else {
        out.push(cmp(OpLt, bound.version))
      }
    None => ()
  }
  Some(out)
}

///|
/// The intersection of two ranges: a version satisfies it exactly when
/// it satisfies both ranges. Pre-release admission is preserved: a
/// pre-release is admitted only when both sides admit it. When the
/// ranges are disjoint the result is the empty range, a single set
/// matching nothing (`<0.0.0-0`).
pub fn Range::intersect(self : Range, other : Range) -> Range {
  let sets : Array[Array[Comparator]] = []
  for a in self.sets {
    for b in other.sets {
      match merge_pair(a, b) {
        Some(merged) => sets.push(merged)
        None => ()
      }
    }
  }
  if sets.length() == 0 {
    sets.push([cmp(OpLt, ver_pre(0, 0, 0, ["0"]))])
  }
  Range::{ sets, }
}

///|
/// The union of two ranges: a version satisfies it when it satisfies
/// either range. The set lists are simply concatenated.
pub fn Range::union(self : Range, other : Range) -> Range {
  let sets : Array[Array[Comparator]] = []
  for s in self.sets {
    sets.push(s)
  }
  for s in other.sets {
    sets.push(s)
  }
  Range::{ sets, }
}

///|
/// Candidate versions that could witness that a set is satisfiable,
/// derived from the set's own comparators: each comparator version,
/// its release form, the next patch release after it, and pre-release
/// variants (`-0`, `-zzzzzz`, the pre-release with `.1` appended, and
/// the pre-release with its last numeric identifier incremented).
/// A set that admits any version admits one of these candidates, except
/// in pathological cases where the only witnesses sit strictly between
/// two adjacent pre-release identifiers (e.g. between `alpha` and
/// `alpha.0` no version exists at all, and the candidates correctly
/// find none).
fn candidate_versions(set : Array[Comparator]) -> Array[Version] {
  let out : Array[Version] = []
  for c in set {
    let v = c.version
    out.push(v)
    out.push(v.clear_prerelease())
    out.push(ver(v.major, v.minor, v.patch + 1))
    if v.prerelease.length() > 0 {
      out.push(ver_pre(v.major, v.minor, v.patch, ["0"]))
      out.push(ver_pre(v.major, v.minor, v.patch, ["zzzzzz"]))
      let extended : Array[String] = []
      for id in v.prerelease {
        extended.push(id)
      }
      extended.push("1")
      out.push(ver_pre(v.major, v.minor, v.patch, extended))
      out.push(
        ver_pre(v.major, v.minor, v.patch, increment_last_numeric(v.prerelease)),
      )
    }
  }
  out
}

///|
/// Whether some version satisfies this comparator set: the set is
/// empty (matches every release), or one of its candidate versions
/// satisfies it. Bounds alone cannot decide this for pre-release
/// intervals (e.g. `>1.2.3 <1.2.4` has non-contradictory bounds but
/// admits nothing, because its only in-between versions are
/// pre-releases no comparator admits), so the candidates are tested
/// with the real satisfaction check, admission rule included.
fn set_has_witness(set : Array[Comparator]) -> Bool {
  if set.length() == 0 {
    return true
  }
  if interval_contradictory(set_interval(set)) {
    return false
  }
  for v in candidate_versions(set) {
    if set_satisfies(set, v) {
      return true
    }
  }
  false
}

///|
/// Whether this range matches no version at all. A range is empty when
/// none of its sets admits a witness version.
pub fn Range::is_empty(self : Range) -> Bool {
  for set in self.sets {
    if set_has_witness(set) {
      return false
    }
  }
  true
}

///|
/// Whether this set admits a pre-release of the given core: some
/// candidate pre-release of that core satisfies the set (bounds and
/// admission rule both applied).
fn set_admits_prerelease_of_core(
  set : Array[Comparator],
  major : Int32,
  minor : Int32,
  patch : Int32,
) -> Bool {
  let candidates = [
    ver_pre(major, minor, patch, ["0"]),
    ver_pre(major, minor, patch, ["zzzzzz"]),
  ]
  for v in candidates {
    if set_satisfies(set, v) {
      return true
    }
  }
  for c in set {
    if c.version.prerelease.length() > 0 &&
      c.version.major == major &&
      c.version.minor == minor &&
      c.version.patch == patch {
      let extended : Array[String] = []
      for id in c.version.prerelease {
        extended.push(id)
      }
      extended.push("1")
      if set_satisfies(set, ver_pre(major, minor, patch, extended)) {
        return true
      }
      if set_satisfies(
          set,
          ver_pre(
            major,
            minor,
            patch,
            increment_last_numeric(c.version.prerelease),
          ),
        ) {
        return true
      }
    }
  }
  false
}

///|
/// Whether every version satisfying `s` also satisfies `t`: the
/// interval of `t` covers the interval of `s`, and every pre-release
/// core `s` admits inside its own interval is also admitted by `t`.
/// Coverage is decided per set pair: a range whose coverage is split
/// across several sets of the other range is not recognised, and
/// `contains` conservatively answers `false` for it.
fn set_covers(t : Array[Comparator], s : Array[Comparator]) -> Bool {
  let iv_t = set_interval(t)
  let iv_s = set_interval(s)
  // Lower end: t must start at or below s, and must include the
  // boundary point whenever s does.
  match (iv_t.lower, iv_s.lower) {
    (None, None) => ()
    (Some(_), None) => return false
    (None, Some(_)) => ()
    (Some(lo), Some(lo_s)) => {
      let ord = compare(lo.version, lo_s.version)
      if ord > 0 {
        return false
      }
      if ord == 0 && lo_s.inclusive && !lo.inclusive {
        return false
      }
    }
  }
  // Upper end, symmetric.
  match (iv_t.upper, iv_s.upper) {
    (None, None) => ()
    (Some(_), None) => return false
    (None, Some(_)) => ()
    (Some(hi), Some(hi_s)) => {
      let ord = compare(hi.version, hi_s.version)
      if ord < 0 {
        return false
      }
      if ord == 0 && hi_s.inclusive && !hi.inclusive {
        return false
      }
    }
  }
  // Pre-release admission: every core s admits inside its interval
  // must be admitted by t as well.
  let admitted_t = admitted_cores(t)
  for core in admitted_cores(s) {
    let (a, b, c) = core
    if set_admits_prerelease_of_core(s, a, b, c) &&
      !core_in_list(admitted_t, a, b, c) {
      return false
    }
  }
  true
}

///|
/// Whether every version satisfying `other` also satisfies this range.
/// Each set of `other` must be covered by a single set of this range
/// (see `set_covers`); split coverage across several sets answers
/// `false`.
pub fn Range::contains(self : Range, other : Range) -> Bool {
  for s in other.sets {
    let mut covered = false
    for t in self.sets {
      if set_covers(t, s) {
        covered = true
      }
    }
    if !covered {
      return false
    }
  }
  true
}

///|
/// The lowest version (by SemVer precedence) in `versions` that
/// satisfies `range`, if any. The counterpart of `max_satisfying`.
pub fn min_satisfying(versions : Array[Version], range : Range) -> Version? {
  let mut best : Version? = None
  for v in versions {
    if range.satisfies(v) {
      match best {
        None => best = Some(v)
        Some(b) => if compare(v, b) < 0 { best = Some(v) }
      }
    }
  }
  best
}
