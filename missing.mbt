///|
/// Missing-value profile of one column.
#derive(Debug)
pub struct MissingInfo {
  name : String
  /// Total rows in the table.
  total : Int32
  /// Rows where the cell is empty or a missing marker
  /// (`.`, `NA`, `N/A`, `null`, `NaN`). Text values are not missing.
  missing : Int32
  /// Rows with a non-missing cell (total - missing).
  present : Int32
  /// missing / total in [0, 1]; 0 for an empty table.
  missing_rate : Double
}

///|
/// Missing-value report for every column of a table, in header order.
/// Run this before merging/regressing: a variable that is 40% missing
/// will quietly shrink your estimation sample (Stata `misstable`).
pub fn missing_report(table : CsvTable) -> Array[MissingInfo] {
  table.headers.map(name => {
    let cells = table.column_strings(name)
    let missing = cells.fold(
      init=0,
      (acc, c) => acc + (if is_missing_marker(c) { 1 } else { 0 }),
    )
    let total = cells.length()
    {
      name,
      total,
      missing,
      present: total - missing,
      missing_rate: if total > 0 {
        missing.to_double() / total.to_double()
      } else {
        0.0
      },
    }
  })
}

///|
/// Render a missing-value report as a Markdown table.
pub fn missing_report_markdown(report : Array[MissingInfo]) -> String {
  let out = StringBuilder()
  out.write_string("| Variable | Total | Present | Missing | Missing % |\n")
  out.write_string("|---|---:|---:|---:|---:|\n")
  for info in report {
    let pct = format_fixed(info.missing_rate * 100.0, 1)
    out.write_string(
      "| \{info.name} | \{info.total} | \{info.present} | " +
      "\{info.missing} | \{pct}% |\n",
    )
  }
  out.to_string()
}

///|
/// True for empty cells and the usual missing markers.
pub fn is_missing_marker(cell : String) -> Bool {
  let s = cell.trim().to_owned()
  s == "" || s == "." || s == "NA" || s == "N/A" || s == "null" || s == "NaN"
}
