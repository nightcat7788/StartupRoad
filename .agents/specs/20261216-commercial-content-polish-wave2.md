# 需求验收契约：商业级内容与感官打磨（二期：拟物商业音效 + 2010s/高光插画 + 传奇高管剧情链 + 1998–2020 商战连续剧）

## 1. 目标与边界
- 在 Wave 1 完成主副双栏、分级吐司与活态演出基础上，补齐**听觉质感、时代视觉记忆点与中后期叙事高潮**，将《创业之路》的商业完整度从 92 分推至 95+ 分发售水位。
- 严格遵守 `PITFALLS.md` 红线：零裸 Hex、`check_ui_tokens.py` 0 违规、`validate_data.py` 0 报错（0 商标词命中）、`untyped_declaration=1` 零警告、`grade_distribution_probe.gd`（`basic=S / partial=SS / full=SSS` 与 2010→2026 爬坡）零漂移。

## 2. 四大核心交付模块

### 模块 A：物理拟物商业音效引擎（`godot_v2/core/audio_synth.gd` + 触发点接入）
- 保留 100% 现有 9 个 SFX key 兼容与既有测试不变量，新增可选外部采样覆写钩子 `_load_sfx_override(kind)`（`res://assets/audio/sfx_<kind>.wav/.ogg`，无外部文件自动走内置物理合成器）。
- 升级内置 DSP 物理拟物合成器（瞬态噪声冲击 + 滤波共振体 + 金属/木质泛音包络，零每帧分配、全内存缓存）：
  - 升级现有键质感：`click`（温润机械键帽咔嗒）、`hover`（极轻纸面摩擦）、`cash`（收银机弹簧叮铃+双硬币轻碰）、`advance`（账本翻页+轻稳落印）、`alert`（低沉木槌双敲）、`ipo_bell`（厚重交易所铜钟共鸣）。
  - 新增 6 个商业情境音效键并在对应真实交互点接线：`stamp`（签约/拍板/审批落印）、`paper`（报刊/年报/契约翻页）、`build`（扩建/买地/建厂木石夯击）、`spark`（研发立项/突破微电火花）、`gavel`（高管任命/并购敲锤）、`toast`（右下角常规吐司轻柔风铃）。
- 补齐 `audio_synth.gd` 单元测试与 headless 验证（采样非全零、限幅安全、新旧 15 键全可播放）。

### 模块 B：2010s 时代横幅 + 5 张高光商战专图（`godot_v2/assets/art/banners/` + `theme_factory.gd` + `event_dialog_panel.gd`）
- 使用 Nano Banana 统一 Opt1 明亮暖石水彩建筑插画风生成 6 张 16:9 横幅（严格无乱码文字）：
  1. `era_2010s.png`：2010s 移动互联创业大街与智能手机玻璃幕墙中关村（修复 `2010–2019` 复用 2000s 横幅的缺口）。
  2. `event_dotcom_winter.png`：2000 互联网寒冬与逆势布局。
  3. `event_ipo_gong.png`：科创板/交易所 IPO 敲钟盛典。
  4. `event_mobile_wave.png`：2012 移动互联网超级入口浪潮。
  5. `event_chip_breakthrough.png`：2018 供应链自主与国产芯魂攻坚实验室。
  6. `event_ai_compute.png`：2020s 智算中心与大模型算力纪元。
- 扩展 `ThemeFactory.get_era_banner_tex(year: int, art_key: String = "") -> Texture2D`：优先按 `art_key` 加载 `banners/<art_key>.png`（带缓存与安全回退），否则按年份精确分档（`<1990` / `<2000` / `<2010` / `<2020` / `>=2020`）；`EventDialogPanel.render_era_event` 透传 `String(ev.get("art_key", ""))` 并为高光/连续剧事件增加章节角标（如 `【商战连续剧 · 第1/3幕】`）。

### 模块 C：CTO / COO / CFO 传奇高管个人 2 幕战略剧情链（`npc_event_sim.gd` + `event_dialog_panel.gd` + `game_state.gd`）
- 复用现有 `pending_npc_event` + `story_flags`（向后兼容旧存档，不新增强制破坏字段），为三位在任传奇高管各新增 1 条 **2 幕专属战略剧情链**（共 6 个剧情节点）：
  1. **CTO 剧情链**（`exec_arc_cto_1` → 6–12 月后 `exec_arc_cto_2`）：核心底层架构重构 vs 抢市场窗口期；第 2 幕依第 1 幕抉择（`story_flags`）回收「技术护城河爆发（永久研发/品质红利）」或「技术债紧急抢修」。
  2. **COO 剧情链**（`exec_arc_coo_1` → 6–12 月后 `exec_arc_coo_2`）：全国渠道下沉与直营体系豪赌；第 2 幕回收「全渠道吞吐飞跃」或「库存积压整顿」。
  3. **CFO 剧情链**（`exec_arc_cfo_1` → 6–12 月后 `exec_arc_cfo_2`）：产业并购基金 / 市值管理与反做空博弈；第 2 幕回收「资本杠杆丰收」或「审计合规风控过关」。
- 触发条件温和不刷屏：高管在任满 3 个月触发第 1 幕（单局每个职位仅触发 1 次），第 2 幕要求对应高管仍在任（若已卸任/离职则安全跳过不崩）；弹窗顶部标明 `【CTO/COO/CFO 专属剧情 · 第1/2幕】` 金色徽章。

### 模块 D：1998–2020 中后期 4 条「3 幕时代商战连续剧」（`events_milestones.json` + `progression_sim.gd`）
- 复用 `events_milestones.json` 既有 `requires_flag` / `set_flag` / `dynamic_window` 机制，新增 4 条跨月 3 幕连环商战剧情（共 12 个事件节点，挂载对应 `art_key` 与 `chain_tag`）：
  1. **2000–2002 千禧网泡抄底战**（`chain_dotcom_1/2/3`，配 `event_dotcom_winter`）：泡沫高点定调 → 寒冬抄底团队/域名资产 → 复苏期市场收割。
  2. **2008–2010 全球金融海啸护盘战**（`chain_gfc_1/2/3`，配 `era_2000s`）：信贷收紧现金保卫战 → 供应链与出口转内销抉择 → 逆周期扩张登顶。
  3. **2012–2015 移动入口补贴大战**（`chain_mobile_1/2/3`，配 `event_mobile_wave`）：端游/PC 转移动押注 → 生态补贴烧钱对抗友商 → 超级入口格局定型。
  4. **2018–2020 芯魂自主供应链突围**（`chain_chip_1/2/3`，配 `event_chip_breakthrough`）：海外断供危机预警 → 联合高校攻关国产替代 → 自主生态反杀与行业封神。
- 数值严格克制（参考现有 `era_events` 现金/声望/研发量级，且高风险选项均留零成本稳健保底项），确保不破坏 `grade_distribution_probe.gd`（`basic=S / partial=SS / full=SSS`）与全自动托管流程。
- 同时为 `progression_sim.gd` 里的 IPO 高光节点 `hl_ipo_ready` 挂载 `art_key: "event_ipo_gong"`，为 `hl_2024_sprint` 挂载 `art_key: "event_ai_compute"`。

## 3. 验收红线
- `check_ui_tokens.py`、`check_inheritance_inversion.py`、`validate_data.py`（含 0 商标词命中）、`update_source_manifest.py --check` 全部通过；
- `run_tests.gd`、`stage2_anim_test.gd`、`stage3_sim_test.gd`、`deep_ui_e2e.gd`、`grade_distribution_probe.gd`（`S/SS/SSS` 零漂移）全部通过；
- 新增针对拟物音效 15 键、高管 2 幕剧情链、1998–2020 4 条 3 幕商战链及 `art_key` 贴图回退的自动化测试；
- OpenGL3 实机截图验真：2010s 时代事件弹窗、高光商战专图弹窗（带章节角标）、高管专属 2 幕剧情弹窗，零拉伸变形、零遮挡、零裸色值。
