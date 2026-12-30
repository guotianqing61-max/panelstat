///|
/// panelstat CLI: panel balance check + Table 1 descriptive statistics.
///
///   moon run cmd/main -- [data.csv] [--id firm] [--time year]
///                        [--vars roa,lev,size] [--format text|md|latex]
/// With no CSV path, built-in demo data (3 firms x 3 years) is used.
async fn main {
  let args = @env.args()
  // args[0] is the program name when present.
  let rest = if args.length() > 0 { args[1:] } else { args[:] }
  let opts = @panelstat.parse_cli_args(rest.to_owned())
  if opts.help {
    println(@panelstat.cli_usage())
    return
  }
  match opts.error {
    Some(msg) => {
      println("error: \{msg}\n")
      println(@panelstat.cli_usage())
      @env.exit(2)
    }
    None => ()
  }
  let csv = match opts.path {
    Some(path) =>
      @fs.read_text(path) catch {
        e => {
          println("error: cannot read \{path}: \{e}")
          @env.exit(1)
        }
      }
    None =>
      "firm,year,roa,lev,size\nA,2019,0.052,0.41,21.3\nA,2020,0.047,0.43,21.5\nA,2021,0.061,0.40,21.8\nB,2019,0.031,0.55,20.1\nB,2020,,0.57,20.2\nB,2021,0.038,0.52,20.6\nC,2019,0.089,0.28,22.4\nC,2020,0.095,0.27,22.7\nC,2021,0.412,0.26,23.0\n"
  }
  let table = @panelstat.parse_csv(csv)
  if table.headers.length() == 0 {
    println("error: empty CSV (no header row)")
    @env.exit(1)
  }
  if table.rows.length() == 0 {
    println("error: CSV has a header row but no data rows")
    @env.exit(1)
  }
  // Unknown key/variable columns are an error with the available column
  // names listed, never a silently skipped section.
  let available = () => {
    let mut s = ""
    for i, h in table.headers {
      if i > 0 {
        s += ", "
      }
      s += h
    }
    s
  }
  for (flag, col) in [("--id", opts.id_col), ("--time", opts.time_col)] {
    if table.column_index(col) is None {
      println(
        "error: \{flag} column '\{col}' not found; available columns: " +
        available(),
      )
      @env.exit(1)
    }
  }
  for name in opts.vars {
    if table.column_index(name) is None {
      println(
        "error: --vars column '\{name}' not found; available columns: " +
        available(),
      )
      @env.exit(1)
    }
  }

  // Variables: explicit --vars, else numeric columns except id/time.
  let vars = if opts.vars.length() > 0 {
    opts.vars
  } else {
    table.headers.filter(h => {
      h != opts.id_col &&
      h != opts.time_col &&
      @panelstat.present_values(table.column_doubles(h)).length() > 0
    })
  }

  if vars.length() == 0 {
    println(
      "error: no numeric variables to summarise; pass --vars or check " +
      "the CSV columns: " +
      available(),
    )
    @env.exit(1)
  }

  // 1. Panel balance check (key columns validated above).
  let has_keys = table.column_index(opts.id_col) is Some(_) &&
    table.column_index(opts.time_col) is Some(_)
  if has_keys {
    let report = @panelstat.check_panel(
      table.column_strings(opts.id_col),
      table.column_strings(opts.time_col),
    )
    println("== Panel balance ==")
    println(
      "entities=\{report.entities} periods=\{report.periods} " +
      "cells=\{report.observed_cells}/\{report.expected_cells} " +
      "balanced=\{report.balanced}",
    )
    for (e, p) in report.missing_cells {
      println("  missing cell: \{e}, \{p}")
    }
    for (e, p) in report.duplicate_cells {
      println("  duplicate cell: \{e}, \{p}")
    }
  }

  // 2. Table 1: descriptive statistics.
  println("\n== Descriptive statistics ==")
  if opts.format == "md" {
    println(@panelstat.table1_markdown(@panelstat.table1_rows(table, vars), 4))
  } else if opts.format == "latex" {
    println(@panelstat.table1_latex(@panelstat.table1_rows(table, vars), 4))
  }
  println(
    "var    N    mean      sd       min      p25    median     p75      max",
  )
  for name in vars {
    let col = table.column_doubles(name)
    match @panelstat.summarize(@panelstat.present_values(col)) {
      Some(s) => {
        let missing = @panelstat.missing_count(col)
        let f = x => @panelstat.format_fixed(x, 4)
        println(
          "\{name}  \{s.n}  \{f(s.mean)}  \{f(s.sd)}  \{f(s.min)}  " +
          "\{f(s.p25)}  \{f(s.median)}  \{f(s.p75)}  \{f(s.max)}" +
          "  (missing \{missing})",
        )
      }
      None => println("\{name}  (no numeric values)")
    }
  }

  // 3. Group means of the first variable by period.
  if vars.length() > 0 && table.column_index(opts.time_col) is Some(_) {
    println("\n== Mean \{vars[0]} by \{opts.time_col} ==")
    for
      (period, s) in @panelstat.group_summarize(
        table.column_strings(opts.time_col),
        table.column_doubles(vars[0]),
      ) {
      let mean_str = @panelstat.format_fixed(s.mean, 4)
      println("\{period}: N=\{s.n} mean=\{mean_str}")
    }
  }

  // 4. Correlation of the first two variables (pairwise deletion).
  if vars.length() >= 2 {
    let r = @panelstat.correlation(
      table.column_doubles(vars[0]),
      table.column_doubles(vars[1]),
    )
    match r {
      Some(v) => println("\ncorr(\{vars[0]}, \{vars[1]}) = \{v}")
      None => println("\ncorr(\{vars[0]}, \{vars[1]}) = n/a")
    }
  }

  // 5. Winsorize the first variable at 1%/99%.
  if vars.length() > 0 {
    let xs = @panelstat.present_values(table.column_doubles(vars[0]))
    if xs.length() > 0 {
      let w = @panelstat.winsorize(xs, 0.01, 0.99)
      let max_before = @panelstat.summarize(xs).unwrap().max
      println("\{vars[0]} max before winsorize: \{max_before}")
      let max_after = @panelstat.summarize(w).unwrap().max
      println("\{vars[0]} max after  winsorize: \{max_after}")
    }
  }

  // 6. Within/between decomposition (xtsum) for each variable.
  if table.column_index(opts.id_col) is Some(_) && vars.length() > 0 {
    println("\n== Within/between (xtsum) ==")
    for name in vars {
      match
        @panelstat.xt_summarize(
          table.column_strings(opts.id_col),
          table.column_doubles(name),
        ) {
        Some(x) => {
          let f = v => @panelstat.format_fixed(v, 4)
          println(
            "\{name}: N=\{x.n} entities=\{x.entities} avgT=\{f(x.avg_t)} " +
            "sd overall=\{f(x.sd_overall)} between=\{f(x.sd_between)} " +
            "within=\{f(x.sd_within)}",
          )
        }
        None => ()
      }
    }
  }

  // 7. Missing-value report for all columns.
  println("\n== Missing values ==")
  if opts.format == "md" {
    println(
      @panelstat.missing_report_markdown(@panelstat.missing_report(table)),
    )
  } else {
    for info in @panelstat.missing_report(table) {
      let pct = @panelstat.format_fixed(info.missing_rate * 100.0, 1)
      println("\{info.name}: missing \{info.missing}/\{info.total} (\{pct}%)")
    }
  }

  // 8. Data dictionary: inferred types for every column.
  println("\n== Data dictionary ==")
  if opts.format == "md" {
    println(
      @panelstat.data_dictionary_markdown(@panelstat.data_dictionary(table)),
    )
  } else {
    for e in @panelstat.data_dictionary(table) {
      println(
        "\{e.name}: \{@panelstat.column_type_name(e.col_type)} " +
        "present=\{e.present} missing=\{e.missing} " +
        "distinct=\{e.distinct} e.g. \{e.example}",
      )
    }
  }
}
