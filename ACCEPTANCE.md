# 验收索引（MoonBit 黑客松 12 月赛季）

panelstat：面向经济学面板数据的描述统计工具包（MoonBit 实现，零第三方依赖）。
本文件把验收指南的 9 条标准逐条映射到仓库内的证据与复现命令，
验收以 2026-12-31 23:59 的仓库快照为准。

## 9 条标准 → 证据

| # | 验收标准 | 证据 | 复现/查看 |
|---|---|---|---|
| 1 | MoonBit 为主要实现语言，moonc ≥ 1.0.0-rc3 | 全部源码为 `.mbt`（`csv/stats/panel/xtsum/missing/dictionary/report/cli.mbt` + `cmd/main/main.mbt`），本地 moonc v1.0.0-rc3；CI 打印 `moon version --all` 与 `moonc -v` | `moonc -v`；CI「Show versions」步骤 |
| 2 | GitHub 仓库公开、提交记录清晰 | 公开仓库 <https://github.com/guotianqing61-max/panelstat>，提交信息按功能/改进分条 | 仓库 Commits 页 |
| 3 | 结构清晰、核心功能完整 | 8 个模块各管一件事：CSV 解析、描述统计、面板平衡检查、xtsum 方差分解、缺失报告、数据字典、Table 1 导出、CLI；README「功能」表逐项对应文件 | `README.md` 功能表；各模块文件头注释 |
| 4 | README 说明目标/安装/使用/示例且可复现 | README 含项目背景、安装（工具链 + `moon add`）、运行命令、完整真实输出、API 一览、与 Stata 命令对照、统计口径 | `README.md`；`moon run cmd/main -- examples/firms.csv` 输出与 README 一致 |
| 5 | CI 覆盖检查、构建、测试 | `.github/workflows/ci.yml`：fmt 检查 → `moon check` → `moon build` → `moon test` → 三个示例冒烟运行 | README 顶部 CI 徽章；Actions 页 |
| 6 | 至少一个可运行示例 | 三个示例数据：`examples/firms.csv`（平衡面板）、`examples/unbalanced.csv`（脏面板）、`examples/realistic_panel.csv`（10 企业 × 5 年真实感面板，含缺年/重复/缺失/极端值）；无参数时跑内置演示数据 | `moon run cmd/main -- examples/realistic_panel.csv --vars roa,lev,size,growth,fin`；`examples/README.md` |
| 7 | 完整测试覆盖核心路径 | `panelstat_test.mbt` 45 个黑盒测试 + README 1 个 `mbt check` 文档测试：CSV 解析、统计口径、面板检查、报表、CLI 参数与错误、端到端集成、边界（空/全缺失/极端分位等） | `moon test` → `Total tests: 46, passed: 46, failed: 0.` |
| 8 | 发布到 mooncakes.io | 包 `guotianqing61-max/panelstat` 0.1.0 已发布，README 含注册表链接与 `moon add guotianqing61-max/panelstat` | <https://mooncakes.io/docs/guotianqing61-max/panelstat> |
| 9 | OSI 认可的开源许可证 | MIT，`LICENSE` 文件 + `moon.mod` 中 `license = "MIT"`；零第三方依赖，无移植代码 | `LICENSE`、`moon.mod` |

## 一条命令看完整演示

```bash
moon run cmd/main -- examples/realistic_panel.csv --vars roa,lev,size,growth,fin
```

输出依次为：面板平衡检查（定位 F10 缺 2019 年、F02 2022 年重复观测）
→ 描述统计表（含缺失计数）→ 分年均值 → 相关系数 → 1%/99% 缩尾
（roa 最大值 0.685 → 约 0.386）→ 组内/组间分解 → 缺失报告 → 数据字典。

## CLI 健壮性

`--help`/`-h` 显示完整用法与退出码；未知选项、缺值、空值、
`--format` 取值非法、id/time 同名在参数解析层报错（退出码 2）；
文件不存在、空 CSV、未知 id/time/变量列名在运行层报错并列出
可用列名（退出码 1），不静默跳过任何一节输出。

## 统计口径

样本标准差（n−1）、type-7 线性插值分位数、成对删除 Pearson 相关、
缩尾为截断替换且不修改原数据——与 Stata/R 默认口径对齐，
对照表见 README「与 Stata 命令对照」；`scripts/verify_stats.py`
用 NumPy 独立重算 `examples/firms.csv` 与 panelstat 输出逐项比对。
