# Changelog

## Unreleased

- 验收补强（2026-12-30）：README 增加可执行 `mbt check` 文档测试
  （`moon test` 共 46 个）；新增 `scripts/verify_stats.py`，用 NumPy
  独立重算 `examples/firms.csv` 的均值/样本 SD/type-7 分位数/成对
  相关/1%·99% 缩尾并与 panelstat 输出逐项比对；`moon info` 已运行，
  `pkg.generated.mbti` 与当前公共 API 一致、无差异。

- 验收证据补强（2026-12-30）：新增 `examples/realistic_panel.csv`
  真实感企业面板演示（10 企业 × 5 年，含缺年/重复/缺失/极端值）与
  `ACCEPTANCE.md` 验收索引（9 条标准逐条映射证据）；CLI 错误提示
  加强——未知选项/缺值/空值/非法 format/id 与 time 同名报错退出码 2，
  未知列名报错并列出可用列名退出码 1，`--help` 补全用法与退出码，
  `--` 结束选项解析、重复变量去重；CI 增加 realistic 示例与
  `--help` 冒烟。

- 验收自查（2026-12-30）：全仓 `moon fmt` 格式化、CI 增加格式检查与
  非平衡示例/Markdown/LaTeX 冒烟；新增 3 个端到端集成测试（共 45 个）；
  README 增加 CI 徽章、mooncakes 链接与 `moon add` 安装说明，
  `README.mbt.md` 与 `README.md` 同步（此前停留在 28 个测试的旧版）。

- CLI：`cmd/main` 支持传 CSV 路径与 `--id/--time/--vars/--format` 选项，
  参数解析抽为可测纯函数 `parse_cli_args`（`cli.mbt`）；无参数时跑内置演示数据。
- Table 1 导出：`table1_rows` + `table1_markdown`（`report.mbt`），
  CLI `--format md` 输出 GitHub 风格 Markdown 表。
- Table 1 LaTeX：`table1_latex` 输出 booktabs 片段，变量名特殊字符自动转义，
  CLI `--format latex`。
- 组内/组间方差分解：`xt_summarize`（`xtsum.mbt`），Stata `xtsum` 风格，
  含组间/组内 SD 与去均值极值；CLI 新增 Within/between 段。
- 缺失值报告：`missing_report` / `missing_report_markdown`（`missing.mbt`），
  每列缺失数与比例；文本值不计为缺失。
- 数据字典：`data_dictionary`（`dictionary.mbt`），列类型推断
  （integer/numeric/text/empty）、不同值个数与示例值，可导出 Markdown。
- 示例与脏数据测试：新增 `examples/unbalanced.csv`（重复观测、个体缺年、
  `NA` 标记）与 `examples/README.md`；测试扩充至 28 个，
  并修复引号字段前有空格时解析失败的问题。
- 文档：README 补 API 一览表、CLI 用法与新模块说明；新增本 CHANGELOG。

## 0.1.0 - 2026-12-25

- 首版：CSV 解析（RFC 4180 子集）、描述统计、分组统计、相关系数、
  面板平衡检查、缩尾处理；13 个测试；内置演示程序与 `examples/firms.csv`。
