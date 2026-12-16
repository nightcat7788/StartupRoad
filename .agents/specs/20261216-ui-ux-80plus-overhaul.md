# 需求验收契约：UI / UX 商业化 80+ 冲刺（v3.2）

## 1. 目标与验收标尺
- 将《创业之路》（Godot 4.3 `gl_compatibility` + GDScript）的 **UI / UX 维度从 67/100 提升至 >= 80/100**（经独立 Claude Opus 5.5 High 只读复审打分 `PASS`），且零回归、零新增 Blocker/Major。
- 全程遵守 Godot 4 静态类型标注、`check_ui_tokens.py`（0 裸 Hex、5 个拆分入口严格在行数预算内，必要时拆出新子视图文件而非挤爆上限）、`update_source_manifest.py --check`、以及 `.agents/wiki/PITFALLS.md` 红线。

## 2. 六大产品与体验交付项
1. **轻薄单通栏 HUD + 现代薄边外壳（`theme_factory.gd` / `ui_widgets.gd` / `main.gd` / `game_panels.gd`）**
   - 顶栏收束为统一 48px 浅瓷毛玻璃通栏（移除厚重 3px/4px 拟物底边与 `attach_brass_hud_rivets` 铆钉噪点），全屏弹窗与卡片改用 `1px` 细冷线 + 柔和冷色投影；
   - 彻底消灭顶栏 `10px` 字号残留，KPI 数值升至 `26–28px` 等宽醒目层级；底栏维持 `推进 1 月` 为唯一金色 Hero CTA；
   - 移动端/窄屏接入 `DisplayServer.get_display_safe_area()` 避让刘海与系统底条（取代硬编码像素贴边）。
2. **研发工坊三步渐进向导 + 老玩家快切（`research_setup_view.gd` + 必要时拆分向导渲染辅助）**
   - 默认以三步向导呈现：`① 选赛道` → `② 三轴规格与雷达` → `③ 团队与预算`，顶部清晰步进指示器、底部常驻「预计品质 · 预算 · 建议售价 · `[立即立项]`」统一汇总条；
   - 移除亮色弹窗内违和的深色 `#214768` 蓝图撞色块，统一冷瓷视觉；提供右上角一键切换「向导 / 单页快配」，保留老玩家效率与全部现有 E2E 按钮/交互契约（代际预算 V1=10..V5+=18、一键贴合主流、负责人选择等全兼容）。
3. **非打断「月报幕」首屏大字 + 收入→成本→净利瀑布条（`report_panel.gd` / `newspaper_panel.gd` / `ui_widgets.gd`）**
   - 常规月结保持非打断心流（不恢复弹窗轰炸）；
   - 打开「总裁看板」总览页与「月度商报」弹窗时，首屏升级为 **「月报幕」英雄卡**：`28–32px` 上月营业净利大数字（盈绿/亏红）+ 复用/新增自定义绘制的 `收入 → 固定/运营成本 → 净利` 比例瀑布条 + 最多 3 条高价值亮点/预警直达按钮，详表与六维评分无缝保留在下层/次级区。
4. **3D 地图铭牌三级 LOD 减噪 + 精准门店浮字（`city_map_view.gd` / `maquette_buildings.gd`）**
   - 铭牌按镜头距离分三级 LOD：远景仅紧凑徽记圆点/简标、中景显示楼名、近景显示楼名 + 单项月度经营 KPI；当 2D 铭牌激活时抑制重复屋顶 `Label3D` 视觉重影；
   - 门店销售回款浮字优先锚定到对应盈利门店地标（不再全部堆在 HQ 或仅首个门店）。
5. **商业级“爽感”微交互（`main.gd` / `city_map_view.gd` / `game_panels.gd` / `ui_widgets.gd`）**
   - **现金回款弧线飞入**：月结正向/负向回款芯片从地图对应建筑沿弧线飞向顶栏现金舱（复用预分配池/轻量 Tween，零 `_process` 堆分配），落地触发现金 `1.0→1.06→1.0` 脉冲 + 绿/红轻闪（亏损轻抖 `2px`）；
   - **推进月翻页时刻 + 面板进出场完整动效**：日期标签轻翻跳动 + 各楼浮字 `60ms` 错峰弹出 + 爆款轻微顿挫感；开窗 `0.18s ease-out-quint`、关窗/抽屉退场平滑且零竞态；Hover 严禁缩放发虚。
6. **清零上轮残留 1 Minor + 4 Nit（`celebration_overlay.gd` / `audio_synth.gd` / `settings_saves_panel.gd` / `estate_panel.gd` / `city_map_view.gd`）**
   - `AnimatedTexture.one_shot = true` 消灭盛典/IPO 视频尾帧 0.15s 闪回；
   - 统一 `audio_synth.gd:365` 与 `settings_saves_panel.gd:544,546` 的 3 月自动存档默认值与「每3月(推荐)」文案；清理 `audio_synth.gd:214-217` 死分支；修正 `estate_panel.gd` 在 `ui_scale=1.35` 下 36px 水平溢出；简化 `city_map_view.gd` 显卡分支注释与判断（按适配器名判断或明确高画质统一档，消除死分支）。

## 3. 边界四态与回归红线
- **四态**：空数据态（首月未结算、无在研/无在售）展示清晰引导文案而非空盒或报错；加载/动画期零遮挡点击与零重复发射信号；报错态给出可执行引导；正常态 1366×820、1920×1080 与移动端 `content_scale_factor=1.25`（656px 虚拟高度）均零溢出。
- **回归门禁**：`check_ui_tokens.py`、`update_source_manifest.py --check`、`compile_shaders.gd`、`run_tests.gd`、`stage2_anim_test.gd`、`stage3_sim_test.gd`、`deep_ui_e2e.gd`（隔离 APPDATA）100% 全绿。
