// Range algebra: intersection, union, emptiness, containment, and
// minimum satisfying version.
//
// Attribution: the containment implementation in this file
// (`contains`, `simple_subset`, and the set/range normalisation
// helpers it uses) is a segment-by-segment MoonBit rewrite of
// node-semver 7.8.6 `ranges/subset.js`, together with the parser
// normalisation rules of `classes/range.js` (null sets dropped from
// a union, an ANY set absorbing the union, `>=0.0.0` treated as
// ANY); it follows the upstream structure and quirks deliberately,
// so that `contains` answers exactly as node-semver `subset()`
// does. That derived portion is distributed under the ISC licence
// below; the remaining original code in this project is
// Apache-2.0 (see LICENSE). See also NOTICE.
//
// The ISC License
//
// Copyright (c) Isaac Z. Schlueter and Contributors
//
// Permission to use, copy, modify, and/or distribute this software
// for any purpose with or without fee is hereby granted, provided
// that the above copyright notice and this permission notice
// appear in all copies.
//
// THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL
// WARRANTIES WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED
// WARRANTIES OF MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE
// AUTHOR BE LIABLE FOR ANY SPECIAL, DIRECT, INDIRECT, OR
// CONSEQUENTIAL DAMAGES OR ANY DAMAGES WHATSOEVER RESULTING FROM
// LOSS OF USE, DATA OR PROFITS, WHETHER IN AN ACTION OF CONTRACT,
// NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF OR IN
// CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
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
/// The union of two ranges: the set lists are concatenated and
/// then normalised exactly as node-semver's parser normalises a
/// `||` union -- null sets are dropped when another set remains,
/// and an ANY set absorbs the whole union. So
/// `parse("*").union(parse("=2.0.0-alpha"))` is `*` and does not
/// admit `2.0.0-alpha`, matching `parse("* || =2.0.0-alpha")`.
pub fn Range::union(self : Range, other : Range) -> Range {
  let sets : Array[Array[Comparator]] = []
  for s in self.sets {
    sets.push(s)
  }
  for s in other.sets {
    sets.push(s)
  }
  Range::{ sets: normalize_sets(sets), }
}

///|
/// The smallest release version at or after a lower bound: a
/// pre-release bound rounds up to its own release (`>1.2.3-alpha`
/// admits 1.2.3), an exclusive release bound moves to the next patch,
/// an inclusive one stays put.
fn smallest_release_at_or_after(v : Version, inclusive : Bool) -> Version {
  if v.prerelease.length() > 0 {
    return ver(v.major, v.minor, v.patch)
  }
  if inclusive {
    return v
  }
  ver(v.major, v.minor, v.patch + 1)
}

///|
/// Whether `hi` is the immediate successor of `lo` in pre-release
/// order: `hi` is `lo` with one extra `"0"` identifier appended.
/// Pre-release order is not dense at that point -- `L.0` is the
/// smallest pre-release above `L` (any longer list starting with `L`
/// is `>= L.0`, and anything differing from `L` earlier is either
/// below `L` or above `L.0`) -- so the open interval `(L, L.0)`
/// holds no pre-release at all. E.g. `>1.2.3-alpha <1.2.3-alpha.0`
/// is empty, while `>1.2.3-alpha <1.2.3-alpha.0.0` is not (witness
/// `1.2.3-alpha.0`). The earlier version of `core_has_witness`
/// assumed density and wrongly reported such intervals non-empty.
fn is_immediate_successor(lo : Version, hi : Version) -> Bool {
  if lo.major != hi.major || lo.minor != hi.minor || lo.patch != hi.patch {
    return false
  }
  let lo_pre = lo.prerelease
  let hi_pre = hi.prerelease
  if lo_pre.length() == 0 || hi_pre.length() != lo_pre.length() + 1 {
    return false
  }
  if hi_pre[hi_pre.length() - 1] != "0" {
    return false
  }
  for i in 0..<lo_pre.length() {
    if hi_pre[i] != lo_pre[i] {
      return false
    }
  }
  true
}

///|
/// Whether the pre-releases of core (a, b, c) contain a version
/// satisfying a set whose interval is `iv`: the pre-releases of one
/// core fill the half-open interval [c-0, c), so a witness exists
/// exactly when that interval meets the set's bounds (a witness at a
/// shared endpoint counts only when both ends include it) -- except
/// for the one non-dense point: an open interval `(L, L.0)` holds no
/// pre-release (see `is_immediate_successor`).
fn core_has_witness(iv : Interval, a : Int32, b : Int32, c : Int32) -> Bool {
  let t0 = ver_pre(a, b, c, ["0"])
  let trel = ver(a, b, c)
  let (lo_v, lo_inc) = match iv.lower {
    None => (t0, true)
    Some(bound) => {
      let ord = compare(bound.version, t0)
      if ord > 0 {
        (bound.version, bound.inclusive)
      } else if ord < 0 {
        (t0, true)
      } else {
        (t0, bound.inclusive)
      }
    }
  }
  let (hi_v, hi_inc) = match iv.upper {
    None => (trel, false)
    Some(bound) => {
      let ord = compare(bound.version, trel)
      if ord < 0 {
        (bound.version, bound.inclusive)
      } else {
        (trel, false)
      }
    }
  }
  let ord = compare(lo_v, hi_v)
  if ord > 0 {
    return false
  }
  if ord == 0 {
    return lo_inc && hi_inc
  }
  // lo < hi: an endpoint is itself the witness when included; with
  // both ends excluded the witness must sit strictly inside, and
  // there is none when the interval is exactly (L, L.0).
  if !lo_inc && !hi_inc && is_immediate_successor(lo_v, hi_v) {
    return false
  }
  true
}

///|
/// Whether some version satisfies this comparator set, decided exactly
/// from the set's interval, without sampling candidate versions: an
/// `=` comparator pins the set to one version, which is tested
/// directly; otherwise a release witness exists exactly when the
/// smallest release at or after the lower bound still meets the upper
/// bound, and a pre-release witness exists exactly when the
/// pre-releases of some core the set admits meet the bounds.
/// (The earlier candidate-sampling version missed witnesses that sit
/// below every comparator version -- e.g. `<1.2.3` admits 0.0.0 -- and
/// witnesses between adjacent pre-release identifiers -- e.g.
/// `>1.2.3-alpha <1.2.3-alpha.1` admits 1.2.3-alpha.0.)
fn set_has_witness(set : Array[Comparator]) -> Bool {
  if set.length() == 0 {
    return true
  }
  // An `=` comparator pins the set to a single version.
  let mut pinned : Version? = None
  for c in set {
    if c.op == OpEq {
      match pinned {
        None => pinned = Some(c.version)
        Some(p) => if compare(p, c.version) != 0 { return false }
      }
    }
  }
  match pinned {
    Some(v) => return set_satisfies(set, v)
    None => ()
  }
  let iv = set_interval(set)
  // Release witness: the smallest release at or after the lower bound.
  let low_v = match iv.lower {
    None => ver(0, 0, 0)
    Some(b) => smallest_release_at_or_after(b.version, b.inclusive)
  }
  let release_ok = match iv.upper {
    None => true
    Some(b) => {
      let ord = compare(low_v, b.version)
      ord < 0 || (ord == 0 && b.inclusive)
    }
  }
  if release_ok {
    return true
  }
  // Pre-release witnesses, one admitted core at a time.
  for core in admitted_cores(set) {
    let (a, b, c) = core
    if core_has_witness(iv, a, b, c) {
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
/// The outcome of comparing one comparator set against another for
/// containment, mirroring node-semver `subset()`'s actual behaviour:
/// a set node recognises as the null set (contradictory bounds, two
/// different pinned versions, or a pin outside its own bounds) is
/// `SubsetNull` and is ignored inside a union; any other set is
/// plainly contained or not. Note the consequence the December
/// review cited: an empty set node does NOT recognise as null --
/// the `(L, L.0)` pre-release gap, or `<0.0.0-0` itself -- is not
/// automatically contained everywhere: `*` does not contain
/// `>1.2.3-alpha <1.2.3-alpha.0` or `>*`, exactly as
/// `subset(sub, '*')` answers in node-semver. (An earlier version
/// answered by mathematical set inclusion and returned true there;
/// the declared semantics is node-semver's, so this follows node.)
priv enum SubsetResult {
  SubsetYes
  SubsetNo
  SubsetNull
}

///|
/// Whether a comparator is the canonical null-set comparator
/// `<0.0.0-0` (what `>*` and `<*` expand to).
fn is_null_comparator(c : Comparator) -> Bool {
  c.op == OpLt &&
  c.version.major == 0 &&
  c.version.minor == 0 &&
  c.version.patch == 0 &&
  c.version.prerelease.length() == 1 &&
  c.version.prerelease[0] == "0"
}

///|
/// Normalise one set the way node-semver's range parser does: a set
/// containing `<0.0.0-0` collapses to just that comparator,
/// `>=0.0.0` is dropped (it is the ANY comparator), and duplicate
/// comparators are removed. An empty result is ANY (matches every
/// release version, but no pre-release).
fn normalize_set(set : Array[Comparator]) -> Array[Comparator] {
  for c in set {
    if is_null_comparator(c) {
      return [c]
    }
  }
  let out : Array[Comparator] = []
  for c in set {
    let is_gte_zero = c.op == OpGte &&
      c.version.major == 0 &&
      c.version.minor == 0 &&
      c.version.patch == 0 &&
      c.version.prerelease.length() == 0
    if is_gte_zero {
      continue
    }
    let mut seen = false
    for d in out {
      if d == c {
        seen = true
      }
    }
    if !seen {
      out.push(c)
    }
  }
  out
}

///|
/// Normalise a list of comparator sets the way node-semver's range
/// parser does: each set is normalised, null sets are dropped from
/// a union that has any other set, and an ANY set absorbs the whole
/// union. The last rule is observable, not cosmetic: node parses
/// `* || =2.0.0-alpha` as plain `*`, so `2.0.0-alpha` does NOT
/// satisfy it -- keeping both branches would let the pre-release in
/// through the second branch. Applied at parse time, in `union`,
/// and before containment checks.
fn normalize_sets(
  raw_sets : Array[Array[Comparator]],
) -> Array[Array[Comparator]] {
  let sets : Array[Array[Comparator]] = []
  for set in raw_sets {
    sets.push(normalize_set(set))
  }
  if sets.length() <= 1 {
    return sets
  }
  let kept : Array[Array[Comparator]] = []
  for set in sets {
    if !(set.length() == 1 && is_null_comparator(set[0])) {
      kept.push(set)
    }
  }
  if kept.length() == 0 {
    return [sets[0]]
  }
  if kept.length() > 1 {
    for set in kept {
      if set.length() == 0 {
        return [set]
      }
    }
  }
  kept
}

///|
/// The stricter of two lower-bound comparators (`>` beats `>=` on
/// the same version).
fn higher_lower_comparator(a : Comparator?, b : Comparator) -> Comparator {
  match a {
    None => b
    Some(x) => {
      let ord = compare(x.version, b.version)
      if ord > 0 {
        x
      } else if ord < 0 {
        b
      } else if b.op == OpGt && x.op == OpGte {
        b
      } else {
        x
      }
    }
  }
}

///|
/// The stricter of two upper-bound comparators (`<` beats `<=` on
/// the same version).
fn lower_upper_comparator(a : Comparator?, b : Comparator) -> Comparator {
  match a {
    None => b
    Some(x) => {
      let ord = compare(x.version, b.version)
      if ord < 0 {
        x
      } else if ord > 0 {
        b
      } else if b.op == OpLt && x.op == OpLte {
        b
      } else {
        x
      }
    }
  }
}

///|
/// Whether one comparator set is contained in another, following
/// node-semver `subset()`'s simple-range rules (see `SubsetResult`).
fn simple_subset(
  sub_in : Array[Comparator],
  dom_in : Array[Comparator],
) -> SubsetResult {
  let mut sub = sub_in
  let mut dom = dom_in
  // ANY (empty set) on either side becomes `>=0.0.0`.
  if sub.length() == 0 {
    if dom.length() == 0 {
      return SubsetYes
    }
    sub = [cmp(OpGte, ver(0, 0, 0))]
  }
  if dom.length() == 0 {
    dom = [cmp(OpGte, ver(0, 0, 0))]
  }
  let eq_versions : Array[Version] = []
  let mut gt : Comparator? = None
  let mut lt : Comparator? = None
  for c in sub {
    match c.op {
      OpGt | OpGte => gt = Some(higher_lower_comparator(gt, c))
      OpLt | OpLte => lt = Some(lower_upper_comparator(lt, c))
      OpEq => {
        let mut seen = false
        for v in eq_versions {
          if compare(v, c.version) == 0 &&
            v.prerelease.length() == c.version.prerelease.length() {
            seen = true
          }
        }
        if !seen {
          eq_versions.push(c.version)
        }
      }
    }
  }
  if eq_versions.length() > 1 {
    return SubsetNull
  }
  let mut gtlt_is_zero = false
  match (gt, lt) {
    (Some(g), Some(l)) => {
      let ord = compare(g.version, l.version)
      if ord > 0 || (ord == 0 && !(g.op == OpGte && l.op == OpLte)) {
        return SubsetNull
      }
      gtlt_is_zero = ord == 0
    }
    _ => ()
  }
  if eq_versions.length() == 1 {
    let v = eq_versions[0]
    match gt {
      Some(g) => if !set_satisfies([g], v) { return SubsetNull }
      None => ()
    }
    match lt {
      Some(l) => if !set_satisfies([l], v) { return SubsetNull }
      None => ()
    }
    for c in dom {
      if !set_satisfies([c], v) {
        return SubsetNo
      }
    }
    return SubsetYes
  }
  // A pre-release bound in the sub range needs a comparator in the
  // dom range naming a pre-release of the same core, or the dom
  // range does not admit those pre-releases. Exception: `<X.Y.Z-0`
  // admits no pre-release of its own core, so it needs none.
  let mut need_gt_pre : (Int32, Int32, Int32)? = None
  match gt {
    Some(g) =>
      if g.version.prerelease.length() > 0 {
        need_gt_pre = Some((g.version.major, g.version.minor, g.version.patch))
      }
    None => ()
  }
  let mut need_lt_pre : (Int32, Int32, Int32)? = None
  match lt {
    Some(l) =>
      if l.version.prerelease.length() > 0 &&
        !(l.op == OpLt &&
        l.version.prerelease.length() == 1 &&
        l.version.prerelease[0] == "0") {
        need_lt_pre = Some((l.version.major, l.version.minor, l.version.patch))
      }
    None => ()
  }
  let mut has_dom_gt = false
  let mut has_dom_lt = false
  for c in dom {
    if c.op == OpGt || c.op == OpGte {
      has_dom_gt = true
    }
    if c.op == OpLt || c.op == OpLte {
      has_dom_lt = true
    }
    match gt {
      Some(g) => {
        match need_gt_pre {
          Some(core) => {
            let (a, b, d) = core
            if c.version.prerelease.length() > 0 &&
              c.version.major == a &&
              c.version.minor == b &&
              c.version.patch == d {
              need_gt_pre = None
            }
          }
          None => ()
        }
        if c.op == OpGt || c.op == OpGte {
          let higher = higher_lower_comparator(Some(g), c)
          if higher == c && !(higher == g) {
            return SubsetNo
          }
        } else if g.op == OpGte && !comparator_test(c, g.version) {
          return SubsetNo
        }
      }
      None => ()
    }
    match lt {
      Some(l) => {
        match need_lt_pre {
          Some(core) => {
            let (a, b, d) = core
            if c.version.prerelease.length() > 0 &&
              c.version.major == a &&
              c.version.minor == b &&
              c.version.patch == d {
              need_lt_pre = None
            }
          }
          None => ()
        }
        if c.op == OpLt || c.op == OpLte {
          let lower = lower_upper_comparator(Some(l), c)
          if lower == c && !(lower == l) {
            return SubsetNo
          }
        } else if l.op == OpLte && !comparator_test(c, l.version) {
          return SubsetNo
        }
      }
      None => ()
    }
    if c.op == OpEq && (gt is Some(_) || lt is Some(_)) && !gtlt_is_zero {
      return SubsetNo
    }
  }
  // A one-sided sub range is not contained in a dom range bounded
  // only on the other side.
  if gt is Some(_) && has_dom_lt && lt is None && !gtlt_is_zero {
    return SubsetNo
  }
  if lt is Some(_) && has_dom_gt && gt is None && !gtlt_is_zero {
    return SubsetNo
  }
  if need_gt_pre is Some(_) || need_lt_pre is Some(_) {
    return SubsetNo
  }
  SubsetYes
}

///|
/// Whether this range contains `other`, with node-semver
/// `subset(other, this)` semantics: each set of `other` must be
/// contained in a single set of this range (split coverage across
/// several sets answers `false`), recognised null sets inside a
/// union are ignored, and an empty set node does not recognise as
/// null -- e.g. `>1.2.3-alpha <1.2.3-alpha.0`, or `>*` -- is not
/// contained in `*` (see `SubsetResult`).
pub fn Range::contains(self : Range, other : Range) -> Bool {
  let dom_sets = normalize_sets(self.sets)
  let sub_sets = normalize_sets(other.sets)
  let mut saw_non_null = false
  for sub in sub_sets {
    let mut covered = false
    for dom in dom_sets {
      match simple_subset(sub, dom) {
        SubsetYes => {
          saw_non_null = true
          covered = true
          break
        }
        SubsetNo => saw_non_null = true
        SubsetNull => ()
      }
    }
    if !covered && saw_non_null {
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
