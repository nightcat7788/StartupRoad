# Godot 4 工程踩坑与红线（PITFALLS）

- **[score/single-source-probe]** Why: 探针或 UI 若本地复刻评分公式/阈值，极易在曲线或阈值调整后产生口径漂移 | Rule: 禁止在探针或 UI 中自算分项或硬编码 `SCORE_MAX`/`GRADE_*` 字面量 -> 必须统一读取 `ProgressionSim.evaluate_final_score` 返回的 `breakdown`、`next_grade_threshold` 与 `ProgressionSim.SCORE_MAX`
- **[score/threshold-headroom]** Why: 当前 `GRADE_SS=90`、`GRADE_SSS=94` 阈值余量较紧（`partial` 最低 91、`full tsinghua` 94），经济或 bot 数值微小改动即可导致翻档 | Rule: 禁止在未跑分布探针的情况下合入经济或评分改动 -> 必须重跑 `grade_distribution_probe.gd` 验证 `basic=S / partial=SS / full=SSS` 零交叉且 2010→2026 持续爬坡
- **[save/backwards-compat]** Why: 旧存档反序列化缺失新追踪字段时若直接按新局默认值初始化，会在首回合误触发首次晋升横幅与编年史 | Rule: 禁止对旧档新增追踪字段使用非静默默认值 -> 必须采用 `GameState.from_dict` 设 `-1` 静默基线、`create_new_game` 设 `2` 的双态初始化
- **[ui/shared-breakdown-budget]** Why: 多面板各自绘制六维评分行会导致视觉/宽度漂移，且 `report_panel.gd` 接近 `check_ui_tokens.py` 的 1000 行上限 | Rule: 禁止在面板内重复实现六维行或使用裸 Hex -> 必须复用 `UiWidgets.make_score_breakdown_rows`（非 compact 保持 `244px` 标签列）与 `UiWidgets.make_score_diagnosis_card`，并确保 `check_ui_tokens.py` 零违规
- **[ui/panel-id-routing]** Why: 快捷跳转传入未在 `game_panels.gd` 注册的 `panel_id`（如 `"finance"`、`"office"`）会触发 `push_error` 并直接关闭弹窗 | Rule: 禁止猜测或硬编码未注册的 `panel_id` -> 必须对照面板注册表使用已存在 ID（如 `ipo` -> `"stocks"`、`reputation` -> `"market"`、`ecosystem` -> `"rivalry"`）
- **[godot4/typing-and-audio]** Why: 项目启用了 `untyped_declaration=1` 且同月多事件并发时易出现横幅遮挡或 `fanfare` 音效叠播 | Rule: 禁止新增无类型声明/无签名 lambda 或直接删改 `celebration_overlay.gd` 锚点 -> 必须为新增变量与 lambda 补全静态类型，并用 `_pending_grade_banner` 排队错峰弹出
- **[exec/dangling-role-cleanup]** Why: 员工解雇、退休或被友商挖角离职时若未同步清理高管席位，会导致 `executives` 残留悬空 ID 并继续触发光环或 UI 异常 | Rule: 禁止仅在 UI 卸任入口清理高管席位 -> 所有移除员工路径（`fire_talent`、退休、`npc_event_sim` 挖角离职）及 `GameState.from_dict` 反序列化必须统一清理并校验在职传奇去重
- **[exec/single-salary-entry]** Why: 高管 `+15%` 津贴若在薪资膨胀、现金流预警与月度发薪处分别乘算，极易造成重复叠加或口径漂移 | Rule: 禁止在发薪或现金流预警处重复乘算高管津贴 -> 必须统一通过 `TalentSim.effective_monthly_salary` 单一入口读取实发月薪
