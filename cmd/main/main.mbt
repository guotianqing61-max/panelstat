///|
/// Demo: descriptive statistics for a small firm-year panel,
/// mirroring the first steps of an empirical economics workflow
/// (balance check -> Table 1 -> correlation -> winsorize).
/// Run with `moon run cmd/main`.
fn main {
  let csv = "firm,year,roa,lev,size\nA,2019,0.052,0.41,21.3\nA,2020,0.047,0.43,21.5\nA,2021,0.061,0.40,21.8\nB,2019,0.031,0.55,20.1\nB,2020,,0.57,20.2\nB,2021,0.038,0.52,20.6\nC,2019,0.089,0.28,22.4\nC,2020,0.095,0.27,22.7\nC,2021,0.412,0.26,23.0\n"
  let table = @panelstat.parse_csv(csv)

  // 1. Panel balance check
  let report = @panelstat.check_panel(
    table.column_strings("firm"),
    table.column_strings("year"),
  )
  println("== Panel balance ==")
  println(
    "entities=\{report.entities} periods=\{report.periods} " +
    "cells=\{report.observed_cells}/\{report.expected_cells} " +
    "balanced=\{report.balanced}",
  )

  // 2. Table 1: descriptive statistics
  println("\n== Descriptive statistics ==")
  println(
    "var    N    mean      sd       min      p25    median     p75      max",
  )
  for name in ["roa", "lev", "size"] {
    let col = table.column_doubles(name)
    let s = @panelstat.summarize(@panelstat.present_values(col)).unwrap()
    let missing = @panelstat.missing_count(col)
    let f = x => @panelstat.format_fixed(x, 4)
    println(
      "\{name}  \{s.n}  \{f(s.mean)}  \{f(s.sd)}  \{f(s.min)}  " +
      "\{f(s.p25)}  \{f(s.median)}  \{f(s.p75)}  \{f(s.max)}" +
      "  (missing \{missing})",
    )
  }

  // 3. Group means by year
  println("\n== Mean ROA by year ==")
  for
    (year, s) in @panelstat.group_summarize(
      table.column_strings("year"),
      table.column_doubles("roa"),
    ) {
    let mean_str = @panelstat.format_fixed(s.mean, 4)
    println("\{year}: N=\{s.n} mean=\{mean_str}")
  }

  // 4. Correlation (pairwise deletion)
  let r = @panelstat.correlation(
    table.column_doubles("roa"),
    table.column_doubles("lev"),
  )
  match r {
    Some(v) => println("\ncorr(roa, lev) = \{v}")
    None => println("\ncorr(roa, lev) = n/a")
  }

  // 5. Winsorize ROA at 1%/99% (the 0.412 outlier is pulled in)
  let roa = @panelstat.present_values(table.column_doubles("roa"))
  let w = @panelstat.winsorize(roa, 0.01, 0.99)
  let max_before = @panelstat.summarize(roa).unwrap().max
  println("roa max before winsorize: \{max_before}")
  let max_after = @panelstat.summarize(w).unwrap().max
  println("roa max after  winsorize: \{max_after}")
}
