///|
/// A parsed CSV table: header row plus data rows.
/// Rows shorter than the header are padded with empty strings so that
/// column access is always in bounds.
#derive(Debug)
pub struct CsvTable {
  headers : Array[String]
  rows : Array[Array[String]]
}

///|
/// Parse CSV text (RFC 4180 subset).
///
/// Supported: quoted fields, embedded commas and newlines inside quotes,
/// doubled quotes (`""`) as an escaped quote, CRLF or LF line endings,
/// and a trailing empty line. The first record is treated as the header.
pub fn parse_csv(text : String) -> CsvTable {
  let records : Array[Array[String]] = []
  let record : Array[String] = []
  let field = StringBuilder()
  let mut in_quotes = false
  let mut field_started = false
  let chars : Array[Char] = []
  for c in text {
    chars.push(c)
  }
  let n = chars.length()
  let mut i = 0
  while i < n {
    let c = chars[i]
    if in_quotes {
      if c == '"' {
        if i + 1 < n && chars[i + 1] == '"' {
          field.write_char('"')
          i += 2
        } else {
          in_quotes = false
          i += 1
        }
      } else {
        field.write_char(c)
        i += 1
      }
    } else if c == '"' &&
      (!field_started || field.to_string().trim().to_owned() == "") {
      // Quoted field, possibly preceded by padding spaces.
      field.reset()
      in_quotes = true
      field_started = true
      i += 1
    } else if c == ',' {
      record.push(field.to_string())
      field.reset()
      field_started = false
      i += 1
    } else if c == '\n' || c == '\r' {
      // Treat CRLF as a single line ending.
      if c == '\r' && i + 1 < n && chars[i + 1] == '\n' {
        i += 1
      }
      record.push(field.to_string())
      field.reset()
      field_started = false
      records.push(record.copy())
      record.clear()
      i += 1
    } else {
      field.write_char(c)
      field_started = true
      i += 1
    }
  }
  // Flush the final record if the text does not end with a newline.
  if field_started || record.length() > 0 {
    record.push(field.to_string())
    records.push(record.copy())
  }
  // Drop trailing blank records (e.g. from a final newline).
  while records.length() > 0 {
    let last = records[records.length() - 1]
    if last.length() == 1 && last[0].trim().to_owned() == "" {
      records.pop() |> ignore
    } else {
      break
    }
  }
  if records.length() == 0 {
    return { headers: [], rows: [], }
  }
  let headers = records[0].map(h => h.trim().to_owned())
  let width = headers.length()
  let rows : Array[Array[String]] = []
  for r in 1..<records.length() {
    let row = records[r].copy()
    while row.length() < width {
      row.push("")
    }
    rows.push(row)
  }
  { headers, rows, }
}

///|
/// Index of a column by header name, or `None` if absent.
pub fn CsvTable::column_index(self : CsvTable, name : String) -> Int32? {
  for i, h in self.headers {
    if h == name {
      return Some(i)
    }
  }
  None
}

///|
/// All values of a column as trimmed strings. Unknown column -> empty array.
pub fn CsvTable::column_strings(
  self : CsvTable,
  name : String,
) -> Array[String] {
  match self.column_index(name) {
    None => []
    Some(idx) => self.rows.map(row => row[idx].trim().to_owned())
  }
}

///|
/// All values of a column as numbers. Empty cells and non-numeric text
/// (including common missing markers such as `.`, `NA`, `null`) become
/// `None`, mirroring how Stata/R treat missing values.
pub fn CsvTable::column_doubles(
  self : CsvTable,
  name : String,
) -> Array[Double?] {
  self.column_strings(name).map(parse_cell)
}

///|
/// Parse one cell into an optional number.
pub fn parse_cell(cell : String) -> Double? {
  let s = cell.trim().to_owned()
  if s == "" || s == "." || s == "NA" || s == "N/A" || s == "null" || s == "NaN" {
    return None
  }
  try @string.parse_double(s) catch {
    _ => None
  } noraise {
    x => Some(x)
  }
}

///|
/// Keep only the present (non-missing) values.
pub fn present_values(xs : Array[Double?]) -> Array[Double] {
  let out : Array[Double] = []
  for x in xs {
    match x {
      Some(v) => out.push(v)
      None => ()
    }
  }
  out
}

///|
/// Count missing values.
pub fn missing_count(xs : Array[Double?]) -> Int32 {
  xs.fold(init=0, (acc, x) => acc + (if x is None { 1 } else { 0 }))
}
