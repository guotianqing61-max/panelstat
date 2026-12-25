///|
/// Within/between variance decomposition of one panel variable,
/// in the spirit of Stata's `xtsum`. It answers: does this variable
/// mostly differ *across* entities (between) or *over time within*
/// an entity (within)? That decides whether fixed effects have
/// variation left to identify from.
#derive(Debug)
pub struct XtSummary {
  /// Total observations (non-missing).
  n : Int32
  /// Number of entities with at least one observation.
  entities : Int32
  /// Average observations per entity (n / entities).
  avg_t : Double
  /// Overall mean.
  mean : Double
  /// Overall sample SD (denominator n - 1).
  sd_overall : Double
  /// Between SD: sample SD of the entity means (denominator G - 1).
  sd_between : Double
  /// Within SD: sqrt( sum (x_it - mean_i)^2 / (n - G) );
  /// 0 when every entity is observed once (n == G).
  sd_within : Double
  /// Overall min / max.
  min : Double
  max : Double
  /// Min / max of entity means.
  min_between : Double
  max_between : Double
  /// Min / max of demeaned values shifted back by the overall mean
  /// (x_it - mean_i + mean), as Stata reports them.
  min_within : Double
  max_within : Double
}

///|
/// Decompose `values` by entity `ids` (parallel arrays; missing values
/// skipped). Returns `None` when there are no observations.
pub fn xt_summarize(
  ids : Array[String],
  values : Array[Double?],
) -> XtSummary? {
  let groups : Map[String, Array[Double]] = Map([])
  let order : Array[String] = []
  let all : Array[Double] = []
  let n_rows = if ids.length() < values.length() {
    ids.length()
  } else {
    values.length()
  }
  for i in 0..<n_rows {
    match values[i] {
      None => ()
      Some(v) => {
        all.push(v)
        match groups.get(ids[i]) {
          Some(arr) => arr.push(v)
          None => {
            groups.set(ids[i], [v])
            order.push(ids[i])
          }
        }
      }
    }
  }
  if all.length() == 0 {
    return None
  }
  let overall = summarize(all).unwrap()
  let g = order.length()
  let entity_means : Array[Double] = []
  let mut ss_within = 0.0
  let mut min_within = 0.0
  let mut max_within = 0.0
  let mut first = true
  for id in order {
    let xs = groups.get(id).unwrap()
    let m = mean(xs).unwrap()
    entity_means.push(m)
    for x in xs {
      let d = x - m
      ss_within += d * d
      let shifted = d + overall.mean
      if first || shifted < min_within {
        min_within = shifted
      }
      if first || shifted > max_within {
        max_within = shifted
      }
      first = false
    }
  }
  let between = summarize(entity_means).unwrap()
  let sd_within = if all.length() > g {
    (ss_within / (all.length() - g).to_double()).sqrt()
  } else {
    0.0
  }
  Some({
    n: all.length(),
    entities: g,
    avg_t: all.length().to_double() / g.to_double(),
    mean: overall.mean,
    sd_overall: overall.sd,
    sd_between: between.sd,
    sd_within,
    min: overall.min,
    max: overall.max,
    min_between: between.min,
    max_between: between.max,
    min_within,
    max_within,
  })
}
