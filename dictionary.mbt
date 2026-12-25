///|
/// Inferred type of a CSV column.
#derive(Debug, Eq)
pub(all) enum ColumnType {
  /// Every non-missing cell is an integer (e.g. year, firm id codes).
  Integer
  /// Every non-missing cell is numeric, at least one non-integer.
  Numeric
  /// At least one non-missing cell is not a number.
  Text
  /// No non-missing cells at all.
  Empty
}

///|
/// One entry of a data dictionary.
#derive(Debug)
pub struct DictionaryEntry {
  name : String
  col_type : ColumnType
  /// Non-missing cells.
  present : Int32
  /// Missing cells (empty or missing marker).
  missing : Int32
  /// Distinct non-missing values.
  distinct : Int32
  /// First non-missing value, as an example ("" if none).
  example : String
}

///|
/// Infer the type of one column from its raw string cells.
pub fn infer_column_type(cells : Array[String]) -> ColumnType {
  let mut seen = false
  let mut all_integer = true
  for cell in cells {
    if is_missing_marker(cell) {
      continue
    }
    seen = true
    match parse_cell(cell) {
      None => return Text
      Some(v) =>
        if v != v.to_int64().to_double() {
          all_integer = false
        }
    }
  }
  if !seen {
    Empty
  } else if all_integer {
    Integer
  } else {
    Numeric
  }
}

///|
/// Human-readable type name: "integer" / "numeric" / "text" / "empty".
pub fn column_type_name(t : ColumnType) -> String {
  match t {
    Integer => "integer"
    Numeric => "numeric"
    Text => "text"
    Empty => "empty"
  }
}

///|
/// Data dictionary for every column of a table, in header order:
/// inferred type, present/missing counts, distinct values, example.
/// The first thing to eyeball after loading a new dataset
/// (Stata `describe` + `codebook`).
pub fn data_dictionary(table : CsvTable) -> Array[DictionaryEntry] {
  table.headers.map(name => {
    let cells = table.column_strings(name)
    let seen : Map[String, Bool] = Map([])
    let mut present = 0
    let mut example = ""
    for cell in cells {
      if !is_missing_marker(cell) {
        present += 1
        seen.set(cell, true)
        if example == "" {
          example = cell
        }
      }
    }
    {
      name,
      col_type: infer_column_type(cells),
      present,
      missing: cells.length() - present,
      distinct: seen.length(),
      example,
    }
  })
}

///|
/// Render a data dictionary as a Markdown table.
pub fn data_dictionary_markdown(entries : Array[DictionaryEntry]) -> String {
  let out = StringBuilder()
  out.write_string(
    "| Variable | Type | Present | Missing | Distinct | Example |\n",
  )
  out.write_string("|---|---|---:|---:|---:|---|\n")
  for e in entries {
    out.write_string(
      "| \{e.name} | \{column_type_name(e.col_type)} | \{e.present} | " +
      "\{e.missing} | \{e.distinct} | \{e.example} |\n",
    )
  }
  out.to_string()
}
