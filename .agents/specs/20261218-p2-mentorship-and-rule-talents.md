# 需求验收契约：P2 老员工退休传帮带继承 + 5 位创始人改规则级专属天赋

## 1. 业务目标
让员工自然衰老退休从「纯文案流失」升级为有情感与战力回报的「薪火相传」，同时让 5 位创始人天赋从单纯百分比折扣升级为真正改变开局节奏与玩法规则的独门特权（且不破坏既有旧档平衡基准）。

## 2. 模块一：老员工退休传帮带继承
- **数据结构**：`GameState` 新增 `retired_legacy: Array`（最多留存 12 条荣誉记录，旧档缺省 `[]`）与 `mentor_links: Dictionary`（`mentor_id_str -> apprentice_id`，旧档缺省 `{}`）；`to_dict`/`from_dict` 严格往返且过滤无效 ID。
- **提前指定接班人**：员工年满 `60` 岁（`age >= 60`）且同部门存在其他年轻在职员工时，可在「人才中心 · 在职团队」操作栏点击/切换「指定接班人」（复用现有 `OptionButton` 或紧凑循环按钮，严格保证 `talent_panel.gd <= 1000` 行）。
- **满 62 岁退休自动传帮带**：
  - 优先继承给已绑定且仍在职的同部门接班人（未绑定或已离职则自动选同部门年龄 `< 60` 且核心能力最高的新锐）。
  - 传承数值：基础技术/商务核心技 `+4`（普通）或 `+7`（传奇/合伙人），若为**手动指定接班人**额外 `+3`（单次上限 `+10`，技能封顶 `99`），接班人忠诚 `+8`。
  - 传奇元老/核心合伙人退休额外留存永久「元老底蕴」光环（研发室 `rd_bonus +0.01`、销售 `sales_bonus +0.01`、管理 `reputation +2`），受既有 `RD_BONUS_CAP` / `SALES_BONUS_CAP` 保护。
  - 写入 `retired_legacy`、重要消息中心与编年史，并同步清理 `mentor_links`（若接班人自身也在 `mentor_links` 被指为师傅则不动）。

## 3. 模块二：5 位创始人「改规则级」专属天赋（叠加于既有百分比之上）
在 `EstateSim.FOUNDER_TALENTS` 保留全部现有数值字段与兼容性的前提下，每项追加 1 条真正改变规则的特权并同步更新 UI 描述文案：
1. **`heir`（海外供应网络）**：`early_overseas_years: 2` — 全球化出海市场解锁年份提前 2 年（2014/2016/2018），且代理大厅高阶商品提前 2 年（24 个月）解锁可见可签。
2. **`speculator`（资本渠道通达）**：`agency_slot_bonus: 2` — 卖场基础代理/在售槽位上限 `+2` 槽，且重点招标冲标免受声望不足惩罚。
3. **`tsinghua`（高校产学研协同）**：`rd_slot_bonus: 1` — 免费获得 `+1` 独立并行研发槽位（开局即可双线研发）。
4. **`researcher`（院所专利壁垒）**：`rd_v1_extra_focus: 1`、`lawsuit_fee_free: true` — 每款初代（V1）自研立项额外获 `+1` 焦点配额点（10→11），且发起海淀法务维权诉讼免律师费。
5. **`comeback`（老商海人脉）**：`poach_rep_disc: 12`、`crisis_grace_once: true` — 挖角友商名将声望门槛 `-12`（最低 0），且每局资金链首次濒临断流时自动触发 1 次免息缓冲救命（补足 1 月刚性缺口并冻结利息 6 个月，`story_flags["comeback_grace_used"]` 防重）。

## 4. 验收底线
- 5 项静态门禁（`check_ui_tokens.py`、`validate_data.py`、`validate_release_presets.py`、`check_inheritance_inversion.py`、`update_source_manifest.py`）全绿（`talent_panel.gd <= 1000` 行）。
- `run_tests.gd`（含 P2 专项单测）、`stage2_anim_test.gd`、`p1_regression.gd`、`ui_smoke_test.gd`、`deep_ui_e2e.gd` 全通过。
- OpenGL 实机截图（开局向导天赋文案、60 岁接班人按钮、天赋特性生效提示）经 `flash` 子代理验收通过。
- 重新打包四平台 `v3.3.1` 并刷新 `builds/win64/`。
