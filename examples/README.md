# 示例数据

- `firms.csv`：平衡面板，3 家企业 × 3 年（2019–2021），含 1 个缺失值
  （B 企业 2020 年 roa）和 1 个极端值（C 企业 2021 年 roa=0.412），
  演示描述统计、缺失计数与缩尾。

  ```bash
  moon run cmd/main -- examples/firms.csv
  ```

- `unbalanced.csv`：非平衡「脏」面板，故意埋了四类真实数据问题，
  演示面板检查如何定位它们：

  1. A 企业 2021 年重复观测一行（duplicate cell）；
  2. B 企业缺 2019 年、C 企业缺 2020 年、D 企业只有 2021 年
     （missing cells，上市/退市造成的非平衡）；
  3. roa 空缺一格、lev 写成 `NA`（缺失标记识别）；
  4. D 企业 roa 为负、lev=0.71（亏损高杠杆企业，极端值）。

  ```bash
  moon run cmd/main -- examples/unbalanced.csv
  # == Panel balance ==
  # entities=4 periods=3 cells=8/12 balanced=false
  #   missing cell: B, 2019
  #   ...
  #   duplicate cell: A, 2021
  ```

- `realistic_panel.csv`：真实感企业面板演示，10 家企业（F01–F10）×
  2019–2023 年，变量 `size`（规模）、`lev`（杠杆）、`roa`、
  `growth`（成长性）、`fin`（金融化）与 `industry`，共 50 行。
  故意埋了实证数据里最常见的五类问题，演示一条命令完成数据体检：

  1. F10 2020 年才上市，缺 2019 年（missing cell，cells=49/50）；
  2. F02 2022 年重复观测一行（duplicate cell）；
  3. 三种缺失写法各一处：F03 2020 年 `roa` 空缺、F07 2022 年
     `growth` 写成 `NA`、F09 2021 年 `fin` 写成 `.`；
  4. F05 2021 年 `roa=0.685` 极端值（资产处置收益），缩尾后
     最大值从 0.685 压到约 0.386；
  5. F08 2020 年困境企业：`lev=0.930`、`growth=-0.720`。

  ```bash
  moon run cmd/main -- examples/realistic_panel.csv \
    --vars roa,lev,size,growth,fin
  # == Panel balance ==
  # entities=10 periods=5 cells=49/50 balanced=false
  #   missing cell: F10, 2019
  #   duplicate cell: F02, 2022
  # ...描述统计 / 分年均值 / 相关 / 缩尾 / xtsum / 缺失报告 / 数据字典
  ```
