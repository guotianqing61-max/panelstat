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
