# panelstat —— 面向经济学面板数据的描述统计工具包

用 MoonBit 编写的面板数据（panel data）描述统计库 + 命令行演示程序。
它把实证经济学研究里每个项目都要重复做的第一步——**数据体检与描述性统计表（Table 1）**——做成一个零依赖、可测试、口径与 Stata/R 一致的小工具。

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

克隆后在项目根目录：

```bash
moon test        # 运行全部测试
moon build       # 构建（默认 wasm 目标）
moon run cmd/main  # 运行演示：平衡检查 → 描述统计表 → 分年均值 → 相关系数 → 缩尾
```

演示输出（节选）：

```
== Panel balance ==
entities=3 periods=3 cells=9/9 balanced=true

== Descriptive statistics ==
var    N    mean      sd       min      p25    median     p75      max
roa  8  0.1031  0.1269  0.0310  0.0448  0.0565  0.0905  0.4120  (missing 1)
...
corr(roa, lev) = Some(-0.6158763473806923)
roa max before winsorize: 0.412
roa max after  winsorize: 0.38981
```

示例数据见 [`examples/firms.csv`](examples/firms.csv)：3 家企业 × 3 年的
ROA、资产负债率（lev）、企业规模（size），含 1 个缺失值和 1 个极端值，
正好演示缺失计数与缩尾。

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
```

## 测试

`panelstat_test.mbt` 共 13 个黑盒测试，覆盖：

- CSV：基本解析、引号/转义、CRLF、缺失标记、不齐行补齐、未知列名；
- 统计：已知数列的均值/标准差/分位数（与手工计算一致）、空与单元素边界、
  分位数插值、缩尾不修改原数组、相关系数 ±1 与零方差、分组顺序与缺失跳过；
- 面板：平衡面板判定、缺失与重复单元格定位；
- 格式化：四舍五入、负零处理。

```bash
moon test
# Total tests: 13, passed: 13, failed: 0.
```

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

- 读取文件路径参数的完整 CLI（`panelstat data.csv --id firm --time year`）；
- 输出 Markdown/LaTeX 格式的 Table 1；
- 组内/组间方差分解（`xtsum` 风格）与去均值（within transformation）。

## 许可证

MIT，见 [LICENSE](LICENSE)。
