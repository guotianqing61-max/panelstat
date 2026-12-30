# panelstat —— 面向经济学面板数据的描述统计工具包

用 MoonBit 编写的面板数据（panel data）描述统计库 + 命令行演示程序。
它把实证经济学研究里每个项目都要重复做的第一步——**数据体检与描述性统计表（Table 1）**——做成一个零依赖、可测试、口径与 Stata/R 一致的小工具。

[![CI](https://github.com/guotianqing61-max/panelstat/actions/workflows/ci.yml/badge.svg)](https://github.com/guotianqing61-max/panelstat/actions/workflows/ci.yml)

- **包注册表**：[guotianqing61-max/panelstat on mooncakes.io](https://mooncakes.io/docs/guotianqing61-max/panelstat)
- **作为库安装**：`moon add guotianqing61-max/panelstat`

## 项目背景

做企业微观面板实证（作者本人的研究方向是国际贸易与投资）时，拿到一份 firm-year 数据后，
在跑任何回归之前必须先回答几个问题：

1. 面板是平衡的吗？哪些企业-年份缺失？有没有重复观测？
2. 每个变量的 N、均值、标准差、分位数是多少？缺失多少？
3. 分年度/分组的均值怎么变？变量间相关性如何？
4. 极端值要不要缩尾（winsorize），缩尾后分布变成什么样？

这些在 Stata 里是 `xtset`、`summarize`、`tabstat`、`pwcorr`、`winsor2` 的组合。
panelstat 用 MoonBit 复刻了这套工作流的核心，口径与主流软件对齐（见下文「统计口径」），
适合作为数据清洗阶段的快速体检工具，也可作为 MoonBit 数值计算的入门示例。

## 功能

| 模块 | 文件 | 功能 |
|---|---|---|
| CSV 解析 | `csv.mbt` | RFC 4180 子集：引号字段、字段内逗号/换行、双引号转义、CRLF；按列名取字符串列/数值列；空值与 `.`/`NA`/`null` 等缺失标记自动识别为缺失 |
| 描述统计 | `stats.mbt` | `summarize`：N、均值、样本标准差、最小值、P25、中位数、P75、最大值；`quantile_sorted` 线性插值分位数；`winsorize` 任意分位缩尾；`correlation` 成对删除的 Pearson 相关系数；`group_summarize` 分组描述统计；`format_fixed` 定点格式化 |
| 面板检查 | `panel.mbt` | `check_panel`：个体数、期数、应有/实有单元格、缺失的个体-年份清单、重复单元格清单、是否平衡 |
| 方差分解 | `xtsum.mbt` | `xt_summarize`：组间（between）/组内（within）标准差分解，Stata `xtsum` 风格，判断变量变异主要来自个体间还是个体内 |
| 缺失报告 | `missing.mbt` | `missing_report`：每列缺失数/比例（Stata `misstable` 风格），可导出 Markdown |
| 数据字典 | `dictionary.mbt` | `data_dictionary`：列类型推断（integer/numeric/text/empty）、非缺失数、不同值个数、示例值（Stata `describe`+`codebook` 风格） |
| 报表导出 | `report.mbt` | `table1_rows` + `table1_markdown` / `table1_latex`：Table 1 一键导出 Markdown 或 booktabs LaTeX 片段，变量名下划线自动转义 |
| CLI | `cli.mbt` + `cmd/main` | 读 CSV 文件参数、`--id/--time/--vars/--format` 选项解析（纯函数可测） |

## 统计口径（与主流软件对齐）

- **标准差**：样本标准差（分母 n−1），同 Stata `summarize`、R `sd`。
- **分位数**：线性插值（type 7），同 R 默认 `quantile`、NumPy 默认方法。
- **相关系数**：成对删除（pairwise deletion），同 Stata `pwcorr`；任一变量方差为 0 时返回 `None`。
- **缩尾**：按分位数截断替换（不是删除），同 Stata `winsor2` 的默认行为；常用 1%/99%。
- **缺失值**：数值列中空单元格与常见缺失标记一律为 `None`，统计时自动跳过并可单独计数。

## 安装与运行

需要 MoonBit 工具链（<https://www.moonbitlang.com/download>）：

```bash
curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash
export PATH="$HOME/.moon/bin:$PATH"
```

作为库加入已有 MoonBit 模块：

```bash
moon add guotianqing61-max/panelstat
```

克隆后在项目根目录：

```bash
moon test        # 运行全部测试
moon build       # 构建（默认 wasm 目标）
moon run cmd/main  # 内置演示数据
moon run cmd/main -- examples/firms.csv              # 分析自己的 CSV
moon run cmd/main -- data.csv --id stkcd --time year --vars roa,lev,size
moon run cmd/main -- data.csv --format md            # Table 1 输出 Markdown
moon run cmd/main -- data.csv --format latex         # Table 1 输出 LaTeX
moon run cmd/main -- --help                          # 全部选项
```

不带 `--vars` 时自动选取除 id/time 外的全部数值列。输出依次为：
面板平衡检查（含缺失/重复单元格清单）→ 描述统计表 → 分期均值 →
相关系数 → 1%/99% 缩尾 → 组内/组间分解 → 缺失报告 → 数据字典。

完整运行示例（`moon run cmd/main -- examples/firms.csv` 的真实输出）：

```
== Panel balance ==
entities=3 periods=3 cells=9/9 balanced=true

== Descriptive statistics ==
var    N    mean      sd       min      p25    median     p75      max
roa  8  0.1031  0.1269  0.0310  0.0448  0.0565  0.0905  0.4120  (missing 1)
lev  9  0.4100  0.1208  0.2600  0.2800  0.4100  0.5200  0.5700  (missing 0)
size  9  21.5111  1.0659  20.1000  20.6000  21.5000  22.4000  23.0000  (missing 0)

== Mean roa by year ==
2019: N=3 mean=0.0573
2020: N=2 mean=0.0710
2021: N=3 mean=0.1703

corr(roa, lev) = -0.6158763473806923
roa max before winsorize: 0.412
roa max after  winsorize: 0.3898099999999999

== Within/between (xtsum) ==
roa: N=8 entities=3 avgT=2.6667 sd overall=0.1269 between=0.0898 within=0.1170
lev: N=9 entities=3 avgT=3.0000 sd overall=0.1208 between=0.1384 within=0.0180
size: N=9 entities=3 avgT=3.0000 sd overall=1.0659 between=1.2002 within=0.2728

== Missing values ==
firm: missing 0/9 (0.0%)
year: missing 0/9 (0.0%)
roa: missing 1/9 (11.1%)
lev: missing 0/9 (0.0%)
size: missing 0/9 (0.0%)
industry: missing 0/9 (0.0%)

== Data dictionary ==
firm: text present=9 missing=0 distinct=3 e.g. A
year: integer present=9 missing=0 distinct=3 e.g. 2019
roa: numeric present=8 missing=1 distinct=8 e.g. 0.052
lev: numeric present=9 missing=0 distinct=9 e.g. 0.41
size: numeric present=9 missing=0 distinct=9 e.g. 21.3
industry: text present=9 missing=0 distinct=2 e.g. manufacturing
```

非平衡脏面板示例 `examples/unbalanced.csv`（重复观测、个体缺年、`NA`）
会被平衡检查逐项定位：`balanced=false`，并列出缺失与重复的
(企业, 年份) 单元格清单。

示例数据见 [`examples/`](examples/README.md)：`firms.csv` 是平衡面板
（3 家企业 × 3 年，含 1 个缺失值和 1 个极端值）；
`unbalanced.csv` 是故意埋了重复观测、个体缺年、`NA` 缺失标记的
非平衡「脏」面板，演示平衡检查如何逐项定位问题；
`realistic_panel.csv` 是真实感企业面板（10 家企业 × 2019–2023 年，
`size/lev/roa/growth/fin`），含上市缺年、重复观测、三种缺失写法与
极端值，一条命令跑完整数据体检：

```bash
moon run cmd/main -- examples/realistic_panel.csv --vars roa,lev,size,growth,fin
# entities=10 periods=5 cells=49/50 balanced=false
#   missing cell: F10, 2019
#   duplicate cell: F02, 2022
```

CLI 对未知选项、缺值、未知列名等一律明确报错并列出可用列名
（退出码 2/1），不静默跳过；`--help` 显示完整用法。
验收标准逐条对应的证据索引见 [ACCEPTANCE.md](ACCEPTANCE.md)。

## 使用示例（库 API）

```moonbit nocheck
let table = @panelstat.parse_csv(csv_text)

// 面板平衡检查
let report = @panelstat.check_panel(
  table.column_strings("firm"),
  table.column_strings("year"),
)
println(report.balanced)
println(report.missing_cells)   // 缺失的 (企业, 年份) 清单

// 描述统计
let roa = table.column_doubles("roa")            // Array[Double?]，缺失为 None
let s = @panelstat.summarize(@panelstat.present_values(roa)).unwrap()
println(s.mean)

// 分年统计、相关系数、1%/99% 缩尾
let by_year = @panelstat.group_summarize(table.column_strings("year"), roa)
let r = @panelstat.correlation(roa, table.column_doubles("lev"))
let roa_w = @panelstat.winsorize(@panelstat.present_values(roa), 0.01, 0.99)

// Table 1 导出 Markdown / LaTeX（论文直接贴）
let rows = @panelstat.table1_rows(table, ["roa", "lev", "size"])
println(@panelstat.table1_markdown(rows, 4))
println(@panelstat.table1_latex(rows, 4))

// 组内/组间分解、缺失报告、数据字典
let x = @panelstat.xt_summarize(table.column_strings("firm"), roa).unwrap()
println(x.sd_between)   // 组间 SD
println(x.sd_within)    // 组内 SD
println(@panelstat.missing_report_markdown(@panelstat.missing_report(table)))
println(
  @panelstat.data_dictionary_markdown(@panelstat.data_dictionary(table)),
)
```


下面这段是可执行文档测试，`moon test` 会真正编译并运行它
（与上方展示用片段不同，改坏 API 会让测试变红）：

```mbt check
///|
test "README smoke: parse, check panel, summarize" {
  let table = @panelstat.parse_csv(
    "firm,year,roa\nA,2020,0.05\nA,2021,0.07\nB,2020,0.03\nB,2021,\n",
  )
  let report = @panelstat.check_panel(
    table.column_strings("firm"),
    table.column_strings("year"),
  )
  assert_true(report.balanced)
  let s = @panelstat.summarize(
    @panelstat.present_values(table.column_doubles("roa")),
  ).unwrap()
  assert_eq(s.n, 3)
  assert_true(s.mean > 0.049 && s.mean < 0.051)
}
```

### API 一览

| 函数 | 签名要点 | 说明 |
|---|---|---|
| `parse_csv` | `String -> CsvTable` | RFC 4180 子集解析 |
| `CsvTable::column_strings / column_doubles` | 按列名取列 | 数值列缺失为 `None` |
| `summarize` | `Array[Double] -> Summary?` | N/均值/SD/极值/四分位数 |
| `quantile_sorted` | 已排序数组 + q | type-7 线性插值 |
| `winsorize` | 数组 + 上下分位 | 截断替换，不改原数组 |
| `correlation` | 两列 `Array[Double?]` | 成对删除 Pearson |
| `group_summarize` | 键列 + 值列 | 分组描述统计，首现顺序 |
| `check_panel` | id 列 + time 列 | 平衡检查，缺失/重复清单 |
| `xt_summarize` | id 列 + 值列 | 组间/组内 SD 分解 |
| `missing_report` | `CsvTable` | 每列缺失数与比例 |
| `data_dictionary` | `CsvTable` | 类型推断与不同值个数 |
| `table1_rows / table1_markdown / table1_latex` | 表 + 变量名 | Table 1 构建与导出 |
| `parse_cli_args / cli_usage` | 参数数组 | CLI 选项解析（纯函数） |
| `format_fixed` | 数 + 小数位 | 定点格式化（四舍五入） |
| `mean / parse_cell / present_values / missing_count` | 基础工具 | 均值、单元格解析、去缺失、缺失计数 |
| `is_missing_marker / column_type_name` | 基础工具 | 缺失标记判定、类型名 |
| `missing_report_markdown / data_dictionary_markdown` | 报告数组 | Markdown 渲染 |
| `latex_escape` | 字符串 | LaTeX 特殊字符转义 |

### 与 Stata 命令对照

| panelstat | Stata | 说明 |
|---|---|---|
| `check_panel` | `xtset` + `xtdescribe` / `duplicates report` | 平衡性、缺失/重复单元格定位 |
| `summarize` | `summarize, detail` | N/均值/样本 SD/四分位数/极值 |
| `table1_markdown / table1_latex` | `tabstat` + `esttab`/`outreg2` | Table 1 导出 Markdown/LaTeX |
| `group_summarize` | `tabstat, by(year)` / `bysort year: summarize` | 分组（分年）描述统计 |
| `correlation` | `pwcorr` | 成对删除 Pearson 相关 |
| `winsorize(xs, 0.01, 0.99)` | `winsor2 x, cuts(1 99) replace` | 1%/99% 缩尾（截断替换） |
| `xt_summarize` | `xtsum` | 组间/组内 SD 分解 |
| `missing_report` | `misstable summarize` | 每列缺失数与比例 |
| `data_dictionary` | `describe` + `codebook` | 类型推断、不同值个数、示例值 |
| `quantile_sorted` | `_pctile` / `summarize, detail` | type-7 线性插值分位数 |

## 测试

`panelstat_test.mbt` 共 45 个黑盒测试，另有上文 1 个 `mbt check`
文档测试（共 46 个），覆盖：

- CSV：基本解析、引号/转义（含引号前空格）、CRLF、缺失标记、不齐行补齐、
  未知列名、百分号/千分位文本不误解析为数字；
- 统计：已知数列的均值/标准差/分位数（与手工计算一致）、空与单元素边界、
  分位数插值、缩尾不修改原数组、相关系数 ±1 与零方差、分组顺序与缺失跳过；
- 面板：平衡判定、缺失与重复单元格定位、非平衡脏面板综合用例；
- 报表：Markdown/LaTeX Table 1 结构与下划线转义、缺失报告、数据字典类型推断；
- CLI：默认参数、位置参数、`--flag=value` 写法、错误选项报错；
- 集成：CSV→面板检查→Table 1（Markdown/LaTeX）全流程、脏面板端到端、
  CLI 参数驱动格式与变量选择；
- 格式化：四舍五入、负零处理；
- 边界：空 CSV/仅表头/单列单观测、全缺失标记、科学计数法与非法文本、
  分位数钳制、缩尾极端分位（0/1 与中位数塌缩）、相关系数样本不足与
  不等长、分组全缺失省略、空面板与全重复面板、单实体 xtsum、
  空 Table 1 渲染、全缺失列数据字典。

```bash
moon test
# Total tests: 46, passed: 46, failed: 0.
```

统计口径另有独立交叉核对：`python3 scripts/verify_stats.py` 用 NumPy
（样本 SD `ddof=1`、type-7 分位数、成对删除相关、1%/99% 缩尾）
重算 `examples/firms.csv` 并与 panelstat 输出逐项比对。

## 技术选择说明

- **为什么用 MoonBit**：静态类型 + `Option` 强制处理缺失值——面板数据里「忘了处理缺失」
  是最常见的静默错误，`Array[Double?]` 让缺失在类型层面可见，编译器逼你处理；
  同时编译到 Wasm，工具将来可直接嵌进网页端数据体检页面。
- **零第三方依赖**：只用 MoonBit core（`string` 包解析浮点数），CSV 解析手写状态机，
  保证可复现、易审计——这也是实证研究对工具链的要求。
- **纯函数设计**：所有统计函数不修改输入（缩尾/排序都先拷贝），
  原始数据永远保留，符合「不篡改原始数据」的研究规范。
- **口径对齐 Stata/R**：见上文，目的是让结果能与论文里 Stata 输出的 Table 1 逐项核对。

## 后续计划

- 去均值（within transformation）与一阶差分，衔接固定效应估计前的数据准备；
- 相关系数矩阵导出（Markdown/LaTeX，带显著性星号需 t 统计量）；
- 按组缩尾（分年度 winsorize，实证中常见口径）；
- 读取 Stata `.dta` / Excel 的可能性调研（保持零依赖则需手写解析，评估中）。

版本历史见 [CHANGELOG.md](CHANGELOG.md)。

## 许可证

MIT，见 [LICENSE](LICENSE)。
