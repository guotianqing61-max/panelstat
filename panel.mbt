///|
/// Result of a panel-balance check over (entity, period) keys.
#derive(Debug)
pub struct PanelReport {
  /// Number of distinct entities.
  entities : Int32
  /// Number of distinct periods.
  periods : Int32
  /// entities * periods: cells in a fully balanced panel.
  expected_cells : Int32
  /// Distinct (entity, period) cells actually observed.
  observed_cells : Int32
  /// (entity, period) cells with no observation, sorted by entity then period.
  missing_cells : Array[(String, String)]
  /// (entity, period) keys that appear more than once.
  duplicate_cells : Array[(String, String)]
  /// True iff no missing and no duplicate cells.
  balanced : Bool
}

///|
/// Check whether a panel is balanced: every entity observed in every
/// period exactly once. This is the first sanity check after merging
/// firm-year data (Stata users know it as `xtset` + `xtdescribe`).
/// `ids` and `times` are parallel arrays, one entry per row.
pub fn check_panel(ids : Array[String], times : Array[String]) -> PanelReport {
  let n = if ids.length() < times.length() {
    ids.length()
  } else {
    times.length()
  }
  let entity_set : Map[String, Bool] = Map([])
  let period_set : Map[String, Bool] = Map([])
  let cell_count : Map[String, Int32] = Map([])
  let sep = "\u{1}"
  for i in 0..<n {
    entity_set.set(ids[i], true)
    period_set.set(times[i], true)
    let key = ids[i] + sep + times[i]
    cell_count.set(key, cell_count.get(key).unwrap_or(0) + 1)
  }
  let entities : Array[String] = []
  entity_set.each((k, _) => entities.push(k))
  entities.sort()
  let periods : Array[String] = []
  period_set.each((k, _) => periods.push(k))
  periods.sort()
  let missing : Array[(String, String)] = []
  let duplicates : Array[(String, String)] = []
  for e in entities {
    for p in periods {
      let count = cell_count.get(e + sep + p).unwrap_or(0)
      if count == 0 {
        missing.push((e, p))
      } else if count > 1 {
        duplicates.push((e, p))
      }
    }
  }
  {
    entities: entities.length(),
    periods: periods.length(),
    expected_cells: entities.length() * periods.length(),
    observed_cells: cell_count.length(),
    missing_cells: missing,
    duplicate_cells: duplicates,
    balanced: missing.length() == 0 && duplicates.length() == 0,
  }
}
