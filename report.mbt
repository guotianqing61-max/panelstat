///|
/// One row of a Table 1: variable name plus its summary statistics.
/// Build rows with `table1_rows`, render with `table1_markdown`
/// or `table1_latex`.
#derive(Debug)
pub struct Table1Row {
  name : String
  summary : Summary
  /// Missing observations in the source column.
  missing : Int32
}

///|
/// Build Table 1 rows for the named variables of a CSV table.
/// Variables with no numeric values are skipped.
pub fn table1_rows(table : CsvTable, vars : Array[String]) -> Array[Table1Row] {
  let rows : Array[Table1Row] = []
  for name in vars {
    let col = table.column_doubles(name)
    match summarize(present_values(col)) {
      Some(s) => rows.push({ name, summary: s, missing: missing_count(col) })
      None => ()
    }
  }
  rows
}

///|
/// Render Table 1 as a GitHub-flavoured Markdown table, ready to paste
/// into a README, issue or draft. Numbers use `decimals` fixed decimals.
pub fn table1_markdown(rows : Array[Table1Row], decimals : Int32) -> String {
  let out = StringBuilder()
  out.write_string(
    "| Variable | N | Mean | SD | Min | P25 | Median | P75 | Max | Missing |\n",
  )
  out.write_string(
    "|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|\n",
  )
  for row in rows {
    let s = row.summary
    let f = x => format_fixed(x, decimals)
    out.write_string(
      "| \{row.name} | \{s.n} | \{f(s.mean)} | \{f(s.sd)} | \{f(s.min)} | " +
      "\{f(s.p25)} | \{f(s.median)} | \{f(s.p75)} | \{f(s.max)} | " +
      "\{row.missing} |\n",
    )
  }
  out.to_string()
}
