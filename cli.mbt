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
  let mut positional_only = false
  while i < args.length() {
    let arg = args[i]
    // `--` ends option parsing: everything after it is a path, even if
    // it starts with a dash.
    if !positional_only && arg == "--" {
      positional_only = true
      i += 1
      continue
    }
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
    if positional_only {
      flag = ""
      inline = None
    }
    // A value must be non-empty and must not swallow the next flag:
    // `--id --time year` is a missing value, not id_col="--time".
    let take_value = () => {
      match inline {
        Some(v) => if v == "" { None } else { Some(v) }
        None =>
          if i + 1 < args.length() && !args[i + 1].has_prefix("-") {
            i += 1
            Some(args[i])
          } else {
            None
          }
      }
    }
    match flag {
      "--help" | "-h" =>
        if inline is Some(_) {
          opts = { ..opts, error: Some("--help takes no value"), }
        } else {
          opts = { ..opts, help: true, }
        }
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
          Some(v) => {
            // Trim, drop empties, de-duplicate keeping first occurrence.
            let vars : Array[String] = []
            for name in v.split(",") {
              let name = name.trim().to_owned()
              if name != "" && !vars.contains(name) {
                vars.push(name)
              }
            }
            if vars.length() == 0 {
              opts = {
                ..opts,
                error: Some("--vars needs at least one variable name"),
              }
            } else {
              opts = { ..opts, vars, }
            }
          }
          None => opts = { ..opts, error: Some("--vars needs a comma list"), }
        }
      "--format" =>
        match take_value() {
          Some(v) =>
            if v == "text" || v == "md" || v == "latex" {
              opts = { ..opts, format: v, }
            } else {
              opts = {
                ..opts,
                error: Some(
                  "unknown --format: " + v + " (expected text, md or latex)",
                ),
              }
            }
          None =>
            opts = { ..opts, error: Some("--format needs text|md|latex"), }
        }
      _ =>
        if !positional_only && flag.has_prefix("-") {
          opts = {
            ..opts,
            error: Some("unknown option: " + flag + " (try --help)"),
          }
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
  if opts.error is None && opts.id_col == opts.time_col {
    opts = { ..opts, error: Some("--id and --time must be different columns"), }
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
  "  --format     text (default), md or latex Table 1 output\n" +
  "  -h, --help   show this help and exit\n" +
  "Options accept both `--flag value` and `--flag=value`; `--` ends\n" +
  "option parsing. Unknown columns are an error, never silently skipped.\n" +
  "examples:\n" +
  "  panelstat examples/realistic_panel.csv\n" +
  "  panelstat data.csv --id stkcd --time year --vars roa,lev,size\n" +
  "  panelstat data.csv --format md\n" +
  "exit codes: 0 ok, 1 unreadable/empty CSV or unknown column,\n" +
  "            2 bad command-line arguments\n"
}
