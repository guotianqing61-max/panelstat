///|
fn approx(a : Double, b : Double) -> Bool {
  let d = a - b
  (if d < 0.0 { -d } else { d }) < 0.000000001
}

///|
test "csv: basic parse with header" {
  let t = @panelstat.parse_csv("firm,year,roa\nA,2020,0.05\nB,2021,0.03\n")
  assert_eq(t.headers, ["firm", "year", "roa"])
  assert_eq(t.rows.length(), 2)
  assert_eq(t.column_strings("firm"), ["A", "B"])
}

///|
test "csv: quoted fields, embedded comma and doubled quotes" {
  let t = @panelstat.parse_csv(
    "name,note\n\"Acme, Inc.\",\"said \"\"hi\"\"\"\n",
  )
  assert_eq(t.rows[0][0], "Acme, Inc.")
  assert_eq(t.rows[0][1], "said \"hi\"")
}

///|
test "csv: CRLF, missing markers and ragged rows" {
  let t = @panelstat.parse_csv("a,b\r\n1,\r\n2,NA\r\n3\r\n")
  let col = t.column_doubles("b")
  assert_eq(col.length(), 3)
  assert_eq(@panelstat.missing_count(col), 3)
  assert_eq(@panelstat.present_values(t.column_doubles("a")), [1.0, 2.0, 3.0])
}

///|
test "csv: unknown column" {
  let t = @panelstat.parse_csv("a\n1\n")
  assert_eq(t.column_index("zzz"), None)
  assert_eq(t.column_strings("zzz"), [])
}

///|
test "summarize: known values" {
  // 1..5: mean 3, sample sd sqrt(2.5), median 3, p25 2, p75 4
  let s = @panelstat.summarize([1.0, 2.0, 3.0, 4.0, 5.0]).unwrap()
  assert_eq(s.n, 5)
  assert_true(approx(s.mean, 3.0))
  assert_true(approx(s.sd, 1.5811388300841898))
  assert_true(approx(s.min, 1.0))
  assert_true(approx(s.p25, 2.0))
  assert_true(approx(s.median, 3.0))
  assert_true(approx(s.p75, 4.0))
  assert_true(approx(s.max, 5.0))
}

///|
test "summarize: empty and singleton" {
  assert_true(@panelstat.summarize([]) is None)
  let s = @panelstat.summarize([7.0]).unwrap()
  assert_true(approx(s.sd, 0.0))
  assert_true(approx(s.median, 7.0))
}

///|
test "quantile: linear interpolation" {
  // sorted [0, 10], q=0.25 -> 2.5
  let q = @panelstat.quantile_sorted([0.0, 10.0], 0.25).unwrap()
  assert_true(approx(q, 2.5))
}

///|
test "winsorize: clips tails, keeps input intact" {
  let xs = [1.0, 2.0, 3.0, 4.0, 100.0]
  let w = @panelstat.winsorize(xs, 0.0, 0.75)
  assert_eq(w, [1.0, 2.0, 3.0, 4.0, 4.0])
  assert_eq(xs[4], 100.0)
}

///|
test "correlation: perfect, negative, pairwise deletion" {
  let xs : Array[Double?] = [Some(1.0), Some(2.0), Some(3.0), None]
  let ys : Array[Double?] = [Some(2.0), Some(4.0), Some(6.0), Some(9.0)]
  assert_true(approx(@panelstat.correlation(xs, ys).unwrap(), 1.0))
  let zs : Array[Double?] = [Some(6.0), Some(4.0), Some(2.0), Some(0.0)]
  assert_true(approx(@panelstat.correlation(xs, zs).unwrap(), -1.0))
  // zero variance -> None
  let flat : Array[Double?] = [Some(1.0), Some(1.0), Some(1.0)]
  assert_true(@panelstat.correlation(flat, flat) is None)
}

///|
test "group_summarize: order and skipping missing" {
  let keys = ["2020", "2020", "2021", "2021", "2021"]
  let vals : Array[Double?] = [
    Some(1.0),
    Some(3.0),
    Some(10.0),
    None,
    Some(20.0),
  ]
  let g = @panelstat.group_summarize(keys, vals)
  assert_eq(g.length(), 2)
  assert_eq(g[0].0, "2020")
  assert_true(approx(g[0].1.mean, 2.0))
  assert_eq(g[1].0, "2021")
  assert_eq(g[1].1.n, 2)
  assert_true(approx(g[1].1.mean, 15.0))
}

///|
test "check_panel: balanced" {
  let r = @panelstat.check_panel(["A", "A", "B", "B"], [
    "2020", "2021", "2020", "2021",
  ])
  assert_true(r.balanced)
  assert_eq(r.entities, 2)
  assert_eq(r.periods, 2)
  assert_eq(r.expected_cells, 4)
  assert_eq(r.observed_cells, 4)
}

///|
test "check_panel: missing and duplicate cells" {
  // B-2021 missing, A-2020 duplicated
  let r = @panelstat.check_panel(["A", "A", "A", "B"], [
    "2020", "2020", "2021", "2020",
  ])
  assert_false(r.balanced)
  assert_eq(r.missing_cells, [("B", "2021")])
  assert_eq(r.duplicate_cells, [("A", "2020")])
}

///|
test "format_fixed" {
  assert_eq(@panelstat.format_fixed(3.14159, 2), "3.14")
  assert_eq(@panelstat.format_fixed(3.145, 2), "3.15")
  assert_eq(@panelstat.format_fixed(-0.004, 2), "0.00")
  assert_eq(@panelstat.format_fixed(12.0, 3), "12.000")
}

///|
test "cli: defaults and positional path" {
  let o = @panelstat.parse_cli_args([])
  assert_true(o.path is None)
  assert_eq(o.id_col, "firm")
  assert_eq(o.format, "text")
  let o2 = @panelstat.parse_cli_args(["data.csv"])
  assert_eq(o2.path, Some("data.csv"))
  assert_true(o2.error is None)
}

///|
test "cli: flags, = spelling and vars list" {
  let o = @panelstat.parse_cli_args([
    "d.csv", "--id", "stkcd", "--time=year", "--vars", "roa, lev ,size", "--format",
    "md",
  ])
  assert_eq(o.id_col, "stkcd")
  assert_eq(o.time_col, "year")
  assert_eq(o.vars, ["roa", "lev", "size"])
  assert_eq(o.format, "md")
}

///|
test "cli: errors" {
  assert_true(@panelstat.parse_cli_args(["--bogus"]).error is Some(_))
  assert_true(@panelstat.parse_cli_args(["--id"]).error is Some(_))
  assert_true(@panelstat.parse_cli_args(["--format", "pdf"]).error is Some(_))
  assert_true(@panelstat.parse_cli_args(["a.csv", "b.csv"]).error is Some(_))
  assert_true(@panelstat.parse_cli_args(["--help"]).help)
  assert_true(@panelstat.parse_cli_args(["-h"]).help)
  // A flag must not swallow the next flag as its value.
  assert_true(
    @panelstat.parse_cli_args(["--id", "--time", "year"]).error is Some(_),
  )
  // Empty inline values and empty variable lists are errors.
  assert_true(@panelstat.parse_cli_args(["--id="]).error is Some(_))
  assert_true(@panelstat.parse_cli_args(["--vars", ",,"]).error is Some(_))
  assert_true(@panelstat.parse_cli_args(["--help=x"]).error is Some(_))
  // id and time must differ.
  assert_true(@panelstat.parse_cli_args(["--id", "year"]).error is Some(_))
  // Duplicate variables are de-duplicated, order preserved.
  assert_eq(@panelstat.parse_cli_args(["--vars", "roa,lev,roa"]).vars, [
    "roa", "lev",
  ])
  // `--` ends option parsing, so a dash-prefixed path stays a path.
  let o = @panelstat.parse_cli_args(["--", "--help"])
  assert_eq(o.path, Some("--help"))
  assert_true(!o.help)
  // Usage documents every option and the exit codes.
  let usage = @panelstat.cli_usage()
  assert_true(usage.contains("--help"))
  assert_true(usage.contains("exit codes"))
}

///|
test "table1_markdown: header, row and missing count" {
  let t = @panelstat.parse_csv(
    "firm,year,roa\nA,2019,0.05\nA,2020,\nB,2019,0.03\n",
  )
  let rows = @panelstat.table1_rows(t, ["roa", "nope"])
  assert_eq(rows.length(), 1)
  assert_eq(rows[0].missing, 1)
  let md = @panelstat.table1_markdown(rows, 4)
  assert_true(md.contains("| Variable | N | Mean |"))
  assert_true(md.contains("| roa | 2 | 0.0400 |"))
  assert_true(md.contains("| 1 |\n"))
}

///|
test "table1_latex: booktabs fragment and underscore escaping" {
  let t = @panelstat.parse_csv("firm,year,roa_w\nA,2019,0.05\nB,2019,0.03\n")
  let tex = @panelstat.table1_latex(@panelstat.table1_rows(t, ["roa_w"]), 4)
  assert_true(tex.contains("\\begin{tabular}{lrrrrrrrrr}"))
  assert_true(tex.contains("roa\\_w & 2 & 0.0400"))
  assert_true(tex.contains("\\bottomrule"))
  assert_eq(@panelstat.latex_escape("a_b%c&d"), "a\\_b\\%c\\&d")
}

///|
test "xt_summarize: between vs within" {
  // A: 1,3 (mean 2); B: 5,7 (mean 6). Overall mean 4.
  // sd_overall = sqrt(20/3); sd_between = sd([2,6]) = sqrt(8);
  // ss_within = 1+1+1+1 = 4, n-G = 2 -> sd_within = sqrt(2).
  let ids = ["A", "A", "B", "B"]
  let vals : Array[Double?] = [Some(1.0), Some(3.0), Some(5.0), Some(7.0)]
  let x = @panelstat.xt_summarize(ids, vals).unwrap()
  assert_eq(x.n, 4)
  assert_eq(x.entities, 2)
  assert_true(approx(x.avg_t, 2.0))
  assert_true(approx(x.mean, 4.0))
  assert_true(approx(x.sd_overall, 2.581988897471611))
  assert_true(approx(x.sd_between, 2.8284271247461903))
  assert_true(approx(x.sd_within, 1.4142135623730951))
  assert_true(approx(x.min_between, 2.0))
  assert_true(approx(x.max_between, 6.0))
  // demeaned + overall mean: 3,5,3,5
  assert_true(approx(x.min_within, 3.0))
  assert_true(approx(x.max_within, 5.0))
}

///|
test "xt_summarize: missing skipped, singleton entities, empty" {
  let ids = ["A", "B", "B"]
  let vals : Array[Double?] = [Some(2.0), None, Some(4.0)]
  let x = @panelstat.xt_summarize(ids, vals).unwrap()
  assert_eq(x.n, 2)
  assert_eq(x.entities, 2)
  assert_true(approx(x.sd_within, 0.0))
  assert_true(@panelstat.xt_summarize([], []) is None)
}

///|
test "missing_report: counts, rate and markdown" {
  let t = @panelstat.parse_csv(
    "firm,roa,note\nA,0.05,x\nB,,y\nC,NA,\nD,0.03,z\n",
  )
  let report = @panelstat.missing_report(t)
  assert_eq(report.length(), 3)
  // firm: text values are present, not missing
  assert_eq(report[0].missing, 0)
  assert_eq(report[1].name, "roa")
  assert_eq(report[1].total, 4)
  assert_eq(report[1].missing, 2)
  assert_eq(report[1].present, 2)
  assert_true(approx(report[1].missing_rate, 0.5))
  let md = @panelstat.missing_report_markdown(report)
  assert_true(md.contains("| roa | 4 | 2 | 2 | 50.0% |"))
}

///|
test "missing_report: empty table" {
  let report = @panelstat.missing_report(@panelstat.parse_csv(""))
  assert_eq(report.length(), 0)
}

///|
test "infer_column_type" {
  assert_eq(
    @panelstat.infer_column_type(["2019", "2020", ""]),
    @panelstat.ColumnType::Integer,
  )
  assert_eq(
    @panelstat.infer_column_type(["0.05", "1", "NA"]),
    @panelstat.ColumnType::Numeric,
  )
  assert_eq(
    @panelstat.infer_column_type(["A", "1"]),
    @panelstat.ColumnType::Text,
  )
  assert_eq(
    @panelstat.infer_column_type(["", "NA", "."]),
    @panelstat.ColumnType::Empty,
  )
}

///|
test "data_dictionary: types, distinct and example" {
  let t = @panelstat.parse_csv(
    "firm,year,roa,industry\nA,2019,0.05,manu\nA,2020,,manu\nB,2019,0.03,serv\n",
  )
  let d = @panelstat.data_dictionary(t)
  assert_eq(d.length(), 4)
  assert_eq(d[0].col_type, @panelstat.ColumnType::Text)
  assert_eq(d[0].distinct, 2)
  assert_eq(d[1].col_type, @panelstat.ColumnType::Integer)
  assert_eq(d[2].col_type, @panelstat.ColumnType::Numeric)
  assert_eq(d[2].missing, 1)
  assert_eq(d[2].example, "0.05")
  let md = @panelstat.data_dictionary_markdown(d)
  assert_true(md.contains("| year | integer | 3 | 0 | 2 | 2019 |"))
}

///|
test "dirty panel: duplicates, gaps and missing markers together" {
  // Mirrors examples/unbalanced.csv: A-2021 duplicated, B/C/D have gaps,
  // one empty roa and one NA lev.
  let csv = "firm,year,roa,lev\n" +
    "A,2019,0.052,0.41\nA,2020,0.047,0.43\nA,2021,0.061,0.40\n" +
    "A,2021,0.061,0.40\nB,2020,,0.57\nB,2021,0.038,NA\n" +
    "C,2019,0.089,0.28\nC,2021,0.412,0.26\nD,2021,-0.015,0.71\n"
  let t = @panelstat.parse_csv(csv)
  let r = @panelstat.check_panel(
    t.column_strings("firm"),
    t.column_strings("year"),
  )
  assert_false(r.balanced)
  assert_eq(r.entities, 4)
  assert_eq(r.periods, 3)
  assert_eq(r.expected_cells, 12)
  assert_eq(r.observed_cells, 8)
  assert_eq(r.duplicate_cells, [("A", "2021")])
  assert_eq(r.missing_cells.length(), 4)
  let report = @panelstat.missing_report(t)
  assert_eq(report[2].missing, 1) // roa empty cell
  assert_eq(report[3].missing, 1) // lev = NA
}

///|
test "csv dirty: BOM-less whitespace, quoted newline, trailing commas" {
  let t = @panelstat.parse_csv(
    " firm , note , roa \n A , \"line1\nline2\" , 0.05 ,\nB,plain,0.03,\n",
  )
  assert_eq(t.headers, ["firm", "note", "roa"])
  assert_eq(t.column_strings("firm"), ["A", "B"])
  assert_eq(t.rows[0][1].trim().to_owned(), "line1\nline2")
  assert_eq(@panelstat.present_values(t.column_doubles("roa")), [0.05, 0.03])
}

///|
test "csv dirty: percent text and thousands separators are not numbers" {
  // "5%" and "1,000" (quoted) must not silently parse as 5 / 1:
  // they surface as missing so the user notices and cleans them.
  let t = @panelstat.parse_csv("x\n5%\n\"1,000\"\n0.5\n")
  let col = t.column_doubles("x")
  assert_eq(@panelstat.missing_count(col), 2)
  assert_eq(@panelstat.present_values(col), [0.5])
  assert_eq(
    @panelstat.infer_column_type(t.column_strings("x")),
    @panelstat.ColumnType::Text,
  )
}

///|
test "stats dirty: constant column and all-missing column" {
  let flat = @panelstat.summarize([2.0, 2.0, 2.0]).unwrap()
  assert_true(approx(flat.sd, 0.0))
  assert_true(approx(flat.p25, 2.0))
  let t = @panelstat.parse_csv("firm,year,x\nA,2019,\nA,2020,NA\n")
  assert_eq(@panelstat.table1_rows(t, ["x"]).length(), 0)
  let d = @panelstat.data_dictionary(t)
  assert_eq(d[2].col_type, @panelstat.ColumnType::Empty)
}

///|
test "edge: empty csv and header only" {
  let empty = @panelstat.parse_csv("")
  assert_eq(empty.headers, [])
  assert_eq(empty.rows.length(), 0)
  let header_only = @panelstat.parse_csv("firm,year,roa\n")
  assert_eq(header_only.headers, ["firm", "year", "roa"])
  assert_eq(header_only.rows.length(), 0)
  assert_eq(header_only.column_doubles("roa").length(), 0)
  assert_eq(@panelstat.table1_rows(header_only, ["roa"]).length(), 0)
}

///|
test "edge: csv only blank lines and no trailing newline" {
  assert_eq(@panelstat.parse_csv("\n\n\n").headers, [])
  let t = @panelstat.parse_csv("a,b\n1,2")
  assert_eq(t.rows.length(), 1)
  assert_eq(@panelstat.present_values(t.column_doubles("b")), [2.0])
}

///|
test "edge: csv single column and single observation" {
  let t = @panelstat.parse_csv("x\n42\n")
  assert_eq(t.headers, ["x"])
  let s = @panelstat.summarize(@panelstat.present_values(t.column_doubles("x"))).unwrap()
  assert_eq(s.n, 1)
  assert_true(approx(s.mean, 42.0))
  assert_true(approx(s.sd, 0.0))
  assert_true(approx(s.min, s.max))
}

///|
test "edge: all missing markers recognised" {
  let t = @panelstat.parse_csv("x\n.\nNA\nN/A\nnull\nNaN\n\n0.5\n")
  let col = t.column_doubles("x")
  assert_eq(@panelstat.missing_count(col), 6)
  assert_eq(@panelstat.present_values(col), [0.5])
  assert_true(@panelstat.is_missing_marker(" NA "))
  assert_false(@panelstat.is_missing_marker("0"))
}

///|
test "edge: parse_cell scientific, signed and invalid" {
  assert_eq(@panelstat.parse_cell("1e3"), Some(1000.0))
  assert_eq(@panelstat.parse_cell("-2.5"), Some(-2.5))
  assert_eq(@panelstat.parse_cell("+3"), Some(3.0))
  assert_eq(@panelstat.parse_cell("abc"), None)
  assert_eq(@panelstat.parse_cell(""), None)
}

///|
test "edge: quantile clamps and empty" {
  assert_true(@panelstat.quantile_sorted([], 0.5) is None)
  assert_eq(@panelstat.quantile_sorted([1.0, 2.0, 3.0], -1.0), Some(1.0))
  assert_eq(@panelstat.quantile_sorted([1.0, 2.0, 3.0], 2.0), Some(3.0))
  assert_eq(@panelstat.quantile_sorted([9.0], 0.99), Some(9.0))
}

///|
test "edge: winsorize extreme quantiles and empty" {
  assert_eq(@panelstat.winsorize([], 0.01, 0.99), [])
  // 0/1 quantiles are min/max: nothing clipped
  assert_eq(@panelstat.winsorize([1.0, 50.0, 100.0], 0.0, 1.0), [
    1.0, 50.0, 100.0,
  ])
  // median/median collapses everything to the median
  assert_eq(@panelstat.winsorize([1.0, 2.0, 3.0, 4.0, 5.0], 0.5, 0.5), [
    3.0, 3.0, 3.0, 3.0, 3.0,
  ])
  assert_eq(@panelstat.winsorize([7.0], 0.01, 0.99), [7.0])
}

///|
test "edge: correlation too few pairs and unequal lengths" {
  let one : Array[Double?] = [Some(1.0), None]
  let two : Array[Double?] = [Some(2.0), Some(3.0)]
  assert_true(@panelstat.correlation(one, two) is None)
  assert_true(@panelstat.correlation([], []) is None)
  // extra tail of the longer array is ignored
  let xs : Array[Double?] = [Some(1.0), Some(2.0), Some(3.0)]
  let ys : Array[Double?] = [Some(1.0), Some(2.0)]
  assert_true(approx(@panelstat.correlation(xs, ys).unwrap(), 1.0))
}

///|
test "edge: group_summarize empty and all-missing groups" {
  assert_eq(@panelstat.group_summarize([], []).length(), 0)
  let keys = ["A", "A", "B"]
  let vals : Array[Double?] = [None, None, Some(5.0)]
  let g = @panelstat.group_summarize(keys, vals)
  // group A has no present values and is omitted
  assert_eq(g.length(), 1)
  assert_eq(g[0].0, "B")
  assert_true(approx(g[0].1.mean, 5.0))
}

///|
test "edge: check_panel empty, single cell, all duplicates" {
  let empty = @panelstat.check_panel([], [])
  assert_eq(empty.entities, 0)
  assert_eq(empty.expected_cells, 0)
  assert_true(empty.balanced)
  let single = @panelstat.check_panel(["A"], ["2020"])
  assert_true(single.balanced)
  assert_eq(single.observed_cells, 1)
  let dup = @panelstat.check_panel(["A", "A", "A"], ["2020", "2020", "2020"])
  assert_false(dup.balanced)
  assert_eq(dup.observed_cells, 1)
  assert_eq(dup.duplicate_cells, [("A", "2020")])
  assert_eq(dup.missing_cells.length(), 0)
}

///|
test "edge: mean empty and negative values" {
  assert_true(@panelstat.mean([]) is None)
  assert_true(approx(@panelstat.mean([-2.0, 2.0]).unwrap(), 0.0))
  let s = @panelstat.summarize([-5.0, -1.0, 0.0]).unwrap()
  assert_true(approx(s.min, -5.0))
  assert_true(approx(s.median, -1.0))
  assert_true(approx(s.max, 0.0))
}

///|
test "edge: format_fixed zero decimals and rounding up" {
  assert_eq(@panelstat.format_fixed(2.5, 0), "3")
  assert_eq(@panelstat.format_fixed(-2.5, 0), "-3")
  assert_eq(@panelstat.format_fixed(0.0, 2), "0.00")
  assert_eq(@panelstat.format_fixed(9.999, 2), "10.00")
}

///|
test "edge: xt_summarize single entity and all missing" {
  let ids = ["A", "A", "A"]
  let vals : Array[Double?] = [Some(1.0), Some(2.0), Some(3.0)]
  let x = @panelstat.xt_summarize(ids, vals).unwrap()
  assert_eq(x.entities, 1)
  assert_true(approx(x.sd_between, 0.0))
  assert_true(approx(x.avg_t, 3.0))
  let none_vals : Array[Double?] = [None, None]
  assert_true(@panelstat.xt_summarize(["A", "B"], none_vals) is None)
}

///|
test "edge: table1 empty rows and dictionary all missing" {
  assert_true(@panelstat.table1_markdown([], 4).contains("| Variable |"))
  assert_true(@panelstat.table1_latex([], 4).contains("\\bottomrule"))
  let t = @panelstat.parse_csv("firm,x\nA,\nB,NA\n")
  let d = @panelstat.data_dictionary(t)
  assert_eq(d[1].col_type, @panelstat.ColumnType::Empty)
  assert_eq(d[1].present, 0)
  assert_eq(d[1].distinct, 0)
  assert_eq(d[1].example, "")
  let report = @panelstat.missing_report(t)
  assert_true(approx(report[1].missing_rate, 1.0))
}

///|
test "integration: full pipeline csv -> panel -> table1 md/latex" {
  let csv = "firm,year,roa,lev\nA,2019,0.05,0.40\nA,2020,0.06,0.42\nB,2019,0.03,0.50\nB,2020,,0.48\n"
  let t = @panelstat.parse_csv(csv)
  let report = @panelstat.check_panel(
    t.column_strings("firm"),
    t.column_strings("year"),
  )
  assert_true(report.balanced)
  assert_eq(report.entities, 2)
  let rows = @panelstat.table1_rows(t, ["roa", "lev"])
  assert_eq(rows.length(), 2)
  assert_eq(rows[0].summary.n, 3)
  assert_eq(rows[0].missing, 1)
  assert_true(@panelstat.table1_markdown(rows, 4).contains("roa"))
  assert_true(@panelstat.table1_latex(rows, 4).contains("\\toprule"))
  let miss = @panelstat.missing_report(t)
  assert_true(approx(miss[2].missing_rate, 0.25))
}

///|
test "integration: unbalanced dirty panel end to end" {
  let csv = "firm,year,x\nA,2019,1\nA,2019,2\nA,2020,3\nB,2020,NA\n"
  let t = @panelstat.parse_csv(csv)
  let report = @panelstat.check_panel(
    t.column_strings("firm"),
    t.column_strings("year"),
  )
  assert_false(report.balanced)
  assert_eq(report.duplicate_cells, [("A", "2019")])
  assert_eq(report.missing_cells, [("B", "2019")])
  let s = @panelstat.summarize(@panelstat.present_values(t.column_doubles("x"))).unwrap()
  assert_eq(s.n, 3)
  assert_true(approx(s.mean, 2.0))
}

///|
test "integration: cli args drive format and vars selection" {
  let opts = @panelstat.parse_cli_args([
    "data.csv", "--id=stkcd", "--time", "year", "--vars", "roa,lev", "--format",
    "latex",
  ])
  assert_true(opts.error is None)
  assert_eq(opts.path, Some("data.csv"))
  assert_eq(opts.id_col, "stkcd")
  assert_eq(opts.vars, ["roa", "lev"])
  assert_eq(opts.format, "latex")
  let bad = @panelstat.parse_cli_args(["--format", "pdf"])
  assert_true(bad.error is Some(_))
}
