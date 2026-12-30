///|
/// Command-line options for the panelstat demo/CLI program.
///
/// Usage:
///   panelstat [data.csv] [--id firm] [--time year]
///             [--vars roa,lev,size] [--format text|md|latex]
/// With no CSV path the built-in demo data is used.
#derive(Debug)
pub struct CliOptions {
  /// CSV file to read; `None` means use the built-in demo data.
  path : String?
  /// Entity (panel id) column name.
  id_col : String
  /// Period (time) column name.
  time_col : String
  /// Variables for Table 1; empty means "auto-detect numeric columns".
  vars : Array[String]
  /// Output format: "text", "md" or "latex".
  format : String
  /// True if --help/-h was given.
  help : Bool
  /// First parse error, if any (unknown flag, missing value, ...).
  error : String?
}

///|
/// Default options: demo data, firm/year keys, text output.
pub fn default_cli_options() -> CliOptions {
  {
    path: None,
    id_col: "firm",
    time_col: "year",
    vars: [],
    format: "text",
    help: false,
    error: None,
  }
}

///|
/// Parse CLI arguments (excluding the program name). Pure function so it
/// can be unit-tested without touching the file system. Supports both
/// `--flag value` and `--flag=value` spellings.
pub fn parse_cli_args(args : Array[String]) -> CliOptions {
  let mut opts = default_cli_options()
  let mut i = 0
  while i < args.length() {
    let arg = args[i]
    // Split --flag=value into (flag, inline value).
    let mut flag = arg
    let mut inline : String? = None
    if arg.has_prefix("--") {
      match arg.find("=") {
        Some(pos) => {
          flag = arg[0:pos].to_owned()
          inline = Some(arg[pos + 1:].to_owned())
        }
        None => ()
      }
    }
    let take_value = () => {
      match inline {
        Some(v) => Some(v)
        None =>
          if i + 1 < args.length() {
            i += 1
            Some(args[i])
          } else {
            None
          }
      }
    }
    match flag {
      "--help" | "-h" => opts = { ..opts, help: true, }
      "--id" =>
        match take_value() {
          Some(v) => opts = { ..opts, id_col: v, }
          None => opts = { ..opts, error: Some("--id needs a column name"), }
        }
      "--time" =>
        match take_value() {
          Some(v) => opts = { ..opts, time_col: v, }
          None => opts = { ..opts, error: Some("--time needs a column name"), }
        }
      "--vars" =>
        match take_value() {
          Some(v) =>
            opts = {
              ..opts,
              vars: v
              .split(",")
              .map(s => s.trim().to_owned())
              .filter(s => s != "")
              .to_array(),
            }
          None => opts = { ..opts, error: Some("--vars needs a comma list"), }
        }
      "--format" =>
        match take_value() {
          Some(v) =>
            if v == "text" || v == "md" || v == "latex" {
              opts = { ..opts, format: v, }
            } else {
              opts = { ..opts, error: Some("unknown --format: " + v), }
            }
          None =>
            opts = { ..opts, error: Some("--format needs text|md|latex"), }
        }
      _ =>
        if flag.has_prefix("-") {
          opts = { ..opts, error: Some("unknown option: " + flag), }
        } else if opts.path is None {
          opts = { ..opts, path: Some(arg), }
        } else {
          opts = { ..opts, error: Some("unexpected extra argument: " + arg), }
        }
    }
    if opts.error is Some(_) {
      break
    }
    i += 1
  }
  opts
}

///|
/// Help text shown for --help and on parse errors.
pub fn cli_usage() -> String {
  "panelstat - panel data descriptive statistics\n" +
  "usage: panelstat [data.csv] [--id firm] [--time year]\n" +
  "                 [--vars roa,lev,size] [--format text|md|latex]\n" +
  "  data.csv     CSV file to analyse (default: built-in demo data)\n" +
  "  --id         entity column name (default: firm)\n" +
  "  --time       period column name (default: year)\n" +
  "  --vars       comma-separated Table 1 variables\n" +
  "               (default: all numeric columns except id/time)\n" +
  "  --format     text (default), md or latex Table 1 output\n"
}
