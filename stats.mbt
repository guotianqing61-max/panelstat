///|
/// Descriptive statistics for one numeric variable, in the layout of a
/// typical economics "Table 1": N, mean, SD, min, quartiles, median, max.
#derive(Debug)
pub struct Summary {
  n : Int32
  mean : Double
  /// Sample standard deviation (denominator n - 1), as in Stata `summarize`.
  sd : Double
  min : Double
  p25 : Double
  median : Double
  p75 : Double
  max : Double
}

///|
/// Arithmetic mean. Empty input -> `None`.
pub fn mean(xs : Array[Double]) -> Double? {
  if xs.length() == 0 {
    return None
  }
  Some(xs.fold(init=0.0, (acc, x) => acc + x) / xs.length().to_double())
}

///|
/// Quantile with linear interpolation (the "type 7" definition used by
/// R's default and NumPy): position h = (n - 1) * q.
/// `sorted` must already be sorted ascending; q is clamped to [0, 1].
pub fn quantile_sorted(sorted : Array[Double], q : Double) -> Double? {
  let n = sorted.length()
  if n == 0 {
    return None
  }
  let qq = if q < 0.0 { 0.0 } else if q > 1.0 { 1.0 } else { q }
  if n == 1 {
    return Some(sorted[0])
  }
  let h = (n - 1).to_double() * qq
  let lo = h.to_int()
  let frac = h - lo.to_double()
  if lo + 1 >= n {
    Some(sorted[n - 1])
  } else {
    Some(sorted[lo] + frac * (sorted[lo + 1] - sorted[lo]))
  }
}

///|
/// Full descriptive statistics. Empty input -> `None`.
/// For a single observation the sample SD is reported as 0.
pub fn summarize(xs : Array[Double]) -> Summary? {
  let n = xs.length()
  if n == 0 {
    return None
  }
  let sorted = xs.copy()
  sorted.sort()
  let m = mean(xs).unwrap()
  let sd = if n > 1 {
    let ss = xs.fold(init=0.0, (acc, x) => acc + (x - m) * (x - m))
    (ss / (n - 1).to_double()).sqrt()
  } else {
    0.0
  }
  Some({
    n,
    mean: m,
    sd,
    min: sorted[0],
    p25: quantile_sorted(sorted, 0.25).unwrap(),
    median: quantile_sorted(sorted, 0.5).unwrap(),
    p75: quantile_sorted(sorted, 0.75).unwrap(),
    max: sorted[n - 1],
  })
}

///|
/// Winsorize at the given lower/upper quantiles (e.g. 0.01 and 0.99 for
/// the 1%/99% winsorizing common in corporate-finance empirics):
/// values below the lower quantile are replaced by it, likewise above.
/// The input array is not modified.
pub fn winsorize(
  xs : Array[Double],
  lower_q : Double,
  upper_q : Double,
) -> Array[Double] {
  if xs.length() == 0 {
    return []
  }
  let sorted = xs.copy()
  sorted.sort()
  let lo = quantile_sorted(sorted, lower_q).unwrap()
  let hi = quantile_sorted(sorted, upper_q).unwrap()
  xs.map(x => if x < lo { lo } else if x > hi { hi } else { x })
}

///|
/// Pearson correlation coefficient over pairwise-complete observations:
/// pairs where either side is missing are dropped (pairwise deletion,
/// as in Stata `pwcorr`). Returns `None` with fewer than 2 complete
/// pairs or zero variance on either side.
pub fn correlation(xs : Array[Double?], ys : Array[Double?]) -> Double? {
  let pairs : Array[(Double, Double)] = []
  let n = if xs.length() < ys.length() { xs.length() } else { ys.length() }
  for i in 0..<n {
    match (xs[i], ys[i]) {
      (Some(a), Some(b)) => pairs.push((a, b))
      _ => ()
    }
  }
  if pairs.length() < 2 {
    return None
  }
  let mx = mean(pairs.map(p => p.0)).unwrap()
  let my = mean(pairs.map(p => p.1)).unwrap()
  let mut sxy = 0.0
  let mut sxx = 0.0
  let mut syy = 0.0
  for p in pairs {
    let dx = p.0 - mx
    let dy = p.1 - my
    sxy += dx * dy
    sxx += dx * dx
    syy += dy * dy
  }
  if sxx == 0.0 || syy == 0.0 {
    return None
  }
  Some(sxy / (sxx * syy).sqrt())
}

///|
/// Group-wise descriptive statistics (e.g. by year, industry or treatment
/// group). Groups appear in first-seen order; missing values are skipped
/// within each group. Groups with no present values are omitted.
pub fn group_summarize(
  keys : Array[String],
  values : Array[Double?],
) -> Array[(String, Summary)] {
  let groups : Map[String, Array[Double]] = Map([])
  let order : Array[String] = []
  let n = if keys.length() < values.length() {
    keys.length()
  } else {
    values.length()
  }
  for i in 0..<n {
    match values[i] {
      None => ()
      Some(v) =>
        match groups.get(keys[i]) {
          Some(arr) => arr.push(v)
          None => {
            groups.set(keys[i], [v])
            order.push(keys[i])
          }
        }
    }
  }
  let out : Array[(String, Summary)] = []
  for k in order {
    match summarize(groups.get(k).unwrap()) {
      Some(s) => out.push((k, s))
      None => ()
    }
  }
  out
}

///|
/// Format a double with a fixed number of decimals, for report tables.
pub fn format_fixed(x : Double, decimals : Int32) -> String {
  let neg = x < 0.0
  let ax = if neg { -x } else { x }
  let mut scale = 1.0
  for _ in 0..<decimals {
    scale *= 10.0
  }
  // Round half up at the requested precision.
  let scaled = (ax * scale + 0.5).to_int64()
  let scale_i = scale.to_int64()
  let int_part = scaled / scale_i
  let frac_part = scaled % scale_i
  let mut frac = frac_part.to_string()
  while frac.length() < decimals {
    frac = "0" + frac
  }
  let sign = if neg && scaled != 0 { "-" } else { "" }
  if decimals == 0 {
    sign + int_part.to_string()
  } else {
    sign + int_part.to_string() + "." + frac
  }
}
