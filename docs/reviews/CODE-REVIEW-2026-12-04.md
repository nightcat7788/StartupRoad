# 深度代码审查报告 · 中关村启示录 2 Godot 原生版（godot_v2）

> **日期**：2026-12-04
> **基线**：`HEAD = 0e61105`。审查开始时为 `b28e78b`，期间新增 `0e61105`（仅改 `scenes/office_interior_view.gd` 的悬停视觉，移除平面矩形框）。除该文件的悬停相关行号外，其余结论与基线无关。
> **范围**：`godot_v2` 全量 —— 28 个 GDScript（约 1.1 万行）、6 个数据 JSON、工程配置、5 个测试脚本、1 个数据生成脚本。
> **方法**：5 个维度并行只读审查（4 个子代理 + 主代理自审「测试链与数据工程」）。**主代理对每条发现独立复核**：读源码核对调用点与数据流、实跑测试链、用临时工程做反向验证。子代理报告一律不直接采信。
> **标注约定**：**[已复核]** = 主代理独立验证通过（读码或实测）；**[代理实测]** = 子代理实机跑出的数值，主代理已复核其代码路径但未复跑该测量；**[待确认]** = 需你确认设计意图。
> **未覆盖**：`remake/`（网页版）本轮不审（11-30 已评审且闸门全绿）；真机 GPU 帧率、真实窗口 GUI 派发无法在本机 headless 验证。

## 摘要

| 维度 | P0 | P1 | P2 |
|---|---|---|---|
| 测试链与发布链（含难度护栏） | 1 | 1 | 6 |
| 经济模拟 | 0 | 4 | 9 |
| 回合 / AI / 事件 / 存档 | 0 | 1 | 9 |
| 渲染与音频 | 0 | 3 | 7 |
| UI 层 | 0 | 1 | 9 |
| **合计** | **1** | **10** | **40** |

> **UI 层覆盖说明**：该维度由子代理通读 5 个文件（`main.gd` 1401 行 / `game_panels.gd` 1879 行 / `v2_panels.gd` 1585 行 / `ui_widgets.gd` 649 行 / `theme_factory.gd` 481 行）后给出结论，主代理对**每一条**独立复核（含用数据实算触发时点）。子代理自述「本机无 Godot」与事实不符（主代理已实跑三套测试），故其「无法动态验证」的声明不成立 —— 凡涉及运行时行为的结论，主代理均已用实跑或读码补齐。

**最需要先做的三件事**

1. **测试链假通过（P0）**：v2 的三个测试套件全部把逻辑放在 `_init()` / `_process()` 里、靠走到末尾的 `quit()` 收尾。运行时脚本错误会让 `_init()` 中断 → 进程**永久挂起**；若加 `--quit-after` 则**退出码 0**。`_process` 型套件更糟：某一步报错后循环继续跳到汇总步，**那一步的断言被静默跳过**、套件仍报绿。已实测坐实，且现有套件里已经有一条**恒真的空跑断言**（车辆 240 帧不越界）。
2. **两条经济口径缺陷 + 一条 UI 截断（P1）**：硬件「外协 120 台/月、单批 80 台」配额在订单补货路径被完全绕过；时代抉择弹窗无支付能力校验，选到 `-¥500,000` 分支可把玩家直接推入破产（强制弹窗不可跳过）；股市终端只渲染前 12 只已挂牌个股，**1996 年 6 月之后 4–8 只股票永久无法买卖**。
3. **难度护栏方向反了（P1）**：测试把「零破产」「全员 SSS」固化成了通过条件；实测 5 个主角全部 SSS、里程碑全 10/10、蒙特卡洛 1800 个月零破产，且**全仓没有任何「领先对手倍数」断言**（网页版有 ≤8× 护栏）。

---

# P0

### [P0-1] v2 测试链对运行时错误零信号：要么永久挂起，要么退出码 0 **[已复核·实测]**

- **位置**：`tests/run_tests.gd:15`（`_init`）+ `:159`（`quit`）；`tests/deep_qa_suite.gd:17` + `:29`；`tests/deep_ui_e2e.gd:37`（`_process` 步进）+ `:305-306`
- **机制**：三个套件都不在主循环里跑断言，而是把全部逻辑塞进 `_init()` 或 `_process()` 的分步分支，靠执行流走到末尾调用 `quit(0 if _failed == 0 else 1)`。
- **实测证据**（临时工程 `%TEMP%\zgc-exitcheck`，未触碰仓库）：

  | 场景 | 结果 |
  |---|---|
  | `_init()` 内断言失败 + `quit(1)` | 退出码 **1**（这一条是好的） |
  | `_init()` 中途运行时错误（字典缺 key / 数组越界） | **进程挂起**（20s 未退出，手动 kill） |
  | 同上 + `--quit-after 3` | 退出码 **0** ← 假通过 |
  | `_process` 型：第 2 步运行时错误，第 5 步汇总 | 输出 `passed=1 failed=0`，退出码 **0** ← 第 2 步的断言被静默跳过 |

- **仓库内已存在的空跑断言**：`tests/deep_qa_suite.gd:500-514` 的「车辆 240 帧 100% 不越界」测试。`CityMapView.new()` 后**从未加入场景树**，而 `scenes/city_map_view.gd:427-429` 的 `_process` 第一行就是 `if not is_visible_in_tree(): return` —— 240 次 `_process(0.066)` 全部立刻返回，车辆 `t` 一帧都没动，`offroad_hits == 0` 恒真。**这条号称守护路网逻辑的回归保护实际什么都没测**（子代理做了正向对照：把 view 加入场景树后 240 帧确实 0 次越界，说明路网逻辑本身是对的，坏的是测试）。
- **加重因素**：全仓**没有任何 runner**（`package.json`、`.bat`、文档均零引用 v2 测试），也没有任何调用带 `--quit-after`。也就是说这套测试只能手工敲 CLI，且一旦出错就挂死在终端。
- **修复方向**：① 给每次调用加 `--quit-after N` 作为兜底（避免挂死），但**不能只靠它**——它会让错误变成退出码 0；② 把断言逻辑从 `_init()`/`_process()` 迁到能被 `await` 的场景里，或在 `_init()` 最外层包一层错误捕获，把「脚本错误」显式转成 `_failed += 1`；③ 给 `deep_ui_e2e` 的每个分步加「本步必须执行」的哨兵（例如每步末尾 `assert(_step_executed == N)`），让被跳过的步变成失败；④ 修掉 `deep_qa_suite.gd:500-514` 的空跑（把 view 加入场景树，或直接循环 `_step_road_agent`，并断言 `t` 确实变化）。

---

# P1

### [P1-1] 硬件「外协配额」在订单补货路径被完全绕过，生产约束失效 **[已复核]**

- **位置**：`core/market_sim.gd:297-307`（关键行 `299`、`305-306`）；对照正确实现 `core/operations_sim.gd:213-217`、`229-230`
- **触发条件**：玩家**无自有工厂**（`EstateSim.total_factory_capacity(state) == 0`）但持有**硬件类自研产品**；`_spawn_monthly_orders`（`market_sim.gd:490-496`）把自研产品放进订单池，招标单 qty = `50 + (turn_index % 4) * 25` → 50/75/100/125 台（`:522`）。玩家点「补齐 N 并交付」。
- **机制**：`market_sim.gd:299` 的产能校验条件是 `is_hw_r and fcap_r > 0 and …` —— **无工厂时整条校验被跳过**；`:305-306` 也只在 `fcap_r > 0` 时记账，**从不写 `state.outsource_used_this_month`**。而 `operations_sim.gd:213-217` 规定无工厂硬件走外协是「120 台/月、单批上限 80 台」。
- **后果**：「建工厂」的核心卖点（无厂 +20% 且受配额限制 / 有厂 −15%~−28%）被抽空：订单路径一次可补 125 台，同月多张订单可叠加（`pending_orders` 上限 4），实际可达 250+ 台/月。UI 上这个按钮还直接显示「补齐%d并交付 (净赚…)」（`ui/game_panels.gd:1180-1182`），玩家看到的是净赚。
- **测试盲区**：现有唯一的 `restock_and_fulfill_order` 测试只覆盖**代理订单**（`tests/deep_qa_suite.gd:370-384`，`product_key = "ag:58"`），硬件自研订单零覆盖。
- **修复方向**：`restock_and_fulfill_order` 的硬件分支改为复用 `OperationsSim.restock_own_product`，或在 `:304` 前补一条与 `operations_sim.gd:213-217` 完全一致的配额判定并对 `deficit` 做 `mini(80, out_rem)` 截断。

### [P1-2] 时代抉择弹窗无支付能力校验，可把玩家直接推入破产 **[已复核]**

- **位置**：`core/progression_sim.gd:105-107`（`state.cash += c_delta`，无任何校验）；破产判定 `core/turn_engine.gd:237`；强制弹窗 `scenes/main.gd:1167-1169` + `ui/game_panels.gd:214-219`（`is_mandatory_panel()` 对 `era_event` 返回 true）
- **触发条件**：推进到 2020 年 4 月 → `ev_2020_ai` 挂起 → 玩家选「All-in 万卡智算集群（-¥500,000 · 研发+10% · 声望+15）」。若此时现金 < ¥300,000 且股票市值 < ¥100,000，结算后现金 < -¥200,000 → 下一次点「下一月」即 `bankrupt = true`，43 年存档作废。
- **数据面**：`data/events_milestones.json` 中负现金选项合计 **-¥2,229,000**（`ev_2020_ai` -500,000 / `ev_2018_supply` -350,000 / `ev_2024_agi` -300,000 / `ev_2013_cloud` -260,000 …）；且 `ev_1995_win95`、`ev_2000_dotcom`、`ev_2003_online`、`ev_1987_ip_war` **两个选项都是负现金**，玩家无论如何都要掏钱。
- **后果**：这是全游戏唯一一条不检查支付能力的资金操作（`sign_agency` / `hire_talent` / `run_spy_operation` / `raise_salary` 均有 cash 校验）。弹窗强制不可跳过，玩家**无法先攒钱或卖股**；UI 只把 `-¥500,000` 渲染成红色徽章（`ui/v2_panels.gd:650-651`），不与当前现金对比，也不提破产线。按钮从不置灰（`v2_panels.gd:653-661`）。
- **修复方向**：`progression_sim.gd:105` 前加闸门（`c_delta < 0 and state.cash < -c_delta` → 返回失败）；`v2_panels.gd:653` 按现金置灰不可负担项并附「当前现金 / 破产线 -¥200,000」提示。

### [P1-3] 地产「扩建」成本未挂年代指数，与买入/租金/建楼口径不一致 **[已复核]**

- **位置**：`core/estate_sim.gd:327`（`var cost: int = 18000 * cur_lvl`，无年代因子）；UI 同口径硬编码 `ui/game_panels.gd:726`
- **对照**：同文件已指数化的三项 —— 买断价 `:67-69`（`era_property_multiplier`，1984→2024 达 **4.8×**）、租金 `:72-75`（2.6×）、建楼造价 `:82-85`（2.4×）。
- **触发条件**：任意已建成站点在 2024 年调用 `upgrade_site`。Lv.1→Lv.5 累计支出恒为 `18000×(1+2+3+4) = ¥180,000`，**与年份无关**。
- **后果**：2024 年的 ¥180,000 扩建费实际购买力 ≈ 1984 年的 ¥37,500（÷4.8）。而扩建收益固定且可观（`:332-339`：每级 +8 工位、+85 卖场容量、+0.12 研发速度、**+260 工厂产能**）。最优策略变成「把扩建全部压到 40 年后做」——正是网页版踩过的「名义值写死 → 后期白嫖」模式。
- **修复方向**：`:327` 改为 `int(round(float(18000 * cur_lvl) * era_property_multiplier(state.year) / 1000.0)) * 1000`，并同步 `game_panels.gd:726` 的展示公式，避免 preview/execute 再次分叉。

### [P1-4] `raise_salary` 无每月次数上限 → 忠诚度可一键刷满，绕过「每月一次深度互动」 **[已复核]**

- **位置**：`core/talent_sim.gd:160-168`（无回合闸门、无现金校验）；调用点 `ui/game_panels.gd:1648-1651`（按钮从不置灰）
- **机制**：每次点击 `loyalty = min(100, loyalty + 14)`。**点击 2 次**即可把忠诚从 75 拉到 100。
- **后果**：
  1. 绕过 `npc_event_sim.gd:123-124` 的「本月已与 X 深度互动过」每月一次约束（`train_staff` 有 `last_trained_turn` 保护，`raise_salary` 是独立入口）。
  2. 忠诚 ≥72 可直接规避「友商重金挖角」危机（`npc_event_sim.gd:491` 只挑 `legendary and loyalty < 72` 的员工）；忠诚 ≥48 可规避离职判定（`talent_sim.gd:244`）。
  3. 代价仅为永久涨薪（`new_s = max(old_s+100, old_s×1.2)`），相对保住传奇人才的收益极低。
- **同类**：`talent_sim.gd:171-176` `reassign_room` **既无回合限制也无任何成本**，员工可在 lab/sales/mgmt 间无限反复横跳。**[待确认]**：这是否等价于「每月免费岗位轮换」套利，取决于 `room_power` 的结算口径。
- **修复方向**：`raise_salary` 内加回合闸门（`last_raise_turn == state.turn_index` → 拒绝）并在成功分支写回；`reassign_room` 一并加闸门。

### [P1-5] 城市地图每帧全图重绘 + 全量排序，CPU 提交开销 ~10.7 ms/帧 **[已复核代码路径·代理实测数值]**

- **位置**：`scenes/city_map_view.gd:457-458`（`_process` 末尾 `if visible: queue_redraw()` **每帧无条件**）；`_draw` 的 Pass 1 `:649-655`（遍历 36×36=1296 格，有视口裁剪）、Pass 2 `:869-877`（**再次遍历全图、无裁剪**，每建筑格 new 一个 Dictionary）、`:879`（每帧对 ~1000 元素 `sort_custom`）
- **实测**：headless A/B（60 帧/段，同一进程）—— 全部视图隐藏 6.7 ms/帧，仅城市视图可见 17.4 ms/帧 → 地图 `_draw` 净增 **~10.7 ms/帧**；用真实 `main.tscn` 复测得 16.6 vs 6.7，结论一致。headless 是空渲染器，**完全没有光栅化开销**，真实构建还要叠加 GPU 侧成本。
- **后果**：16.6 ms 的 60fps 预算中，仅提交画布指令就占约 64%；渲染后端是 `gl_compatibility`（`project.godot:22`），集成显卡上必然掉到 30fps 以下。
- **修复方向**：静态层（地面/水面/路缘）渲染一次缓存进 `ImageTexture`/`SubViewport`，仅在 `cam_offset`/`cam_zoom`/`era`/`month` 变化时重绘；Pass 2 先用 `_iso_to_screen` 预判可见性再排序；把 `_draw_iso_diamond` 里的 `PackedVector2Array` 提到类级复用。

### [P1-6] BGM 时代切换在主线程同步合成，单次 103–140 ms 整帧冻结 **[已复核代码路径·代理实测数值]**

- **位置**：`core/audio_synth.gd:169-170`（`_bgm_player.stream = _get_bgm_wav(current_era)` 同步生成）→ `:228-285`（逐样本 `sin`/`fmod` 生成 8.8–11.3 万帧 PCM）
- **触发源**：① `scenes/main.gd:1356` `_sync_all_views()` → `_audio.set_era_year(state.year)`，43 年共 3 次；② **`scenes/intro_scroll_overlay.gd:241-242`** —— 开场长卷每翻一章就调一次（章节年份 1984/1994/2005/2022），**20 秒开场内触发 3 次**，且都在滚动动画中途。
- **实测**：单时代合成耗时 **136.9 / 103.1 / 109.7 / 139.5 ms**。
- **后果**：每次时代切换硬卡 100–140 ms（掉 6–8 帧）；开场长卷会肉眼可见地「顿住」三次。
- **修复方向**：改 `WorkerThreadPool` 后台生成 PCM、主线程只做 stream 交换；或启动阶段一次性预生成 4 个时代；或按帧分片摊销。

### [P1-7] 办公室头像环形缓存「整表清空」，周期性 ~81 ms 卡顿 **[已复核]**

- **位置**：`scenes/office_interior_view.gd:973-1025`（`_get_ringed_portrait`，104×104 逐像素 GDScript 循环）；`:976-977` 缓存键 = `头像 RID + 忠诚度 5% 分桶 + 选中位`；`:980-981` `if _ring_portrait_cache.size() > 160: _ring_portrait_cache.clear()`
- **触发条件**：忠诚度每回合漂移 → 每名员工每跨一个分桶产生一个新键。30 名员工约每 5 轮冲破 160 上限 → **全量清空** → 下次 `refresh_drawer()` 必须重算全部头像。
- **实测**：单张环形头像生成 **2.58–2.90 ms**；30 人全量重算 ≈ **81 ms** 整帧卡顿。
- **后果**：中后期办公室视图反复出现 80 ms 级掉帧；且清空是「一刀切」，把仍有效的键一起丢掉。
- **修复方向**：改 LRU 逐出（每次只淘汰最旧的 ~32 项）；或把忠诚度圆环改成运行时 `draw_arc`，不再预烘焙纹理。

### [P1-8] 难度护栏方向反了：测试把「零破产 / 全员 SSS」固化为通过条件 **[已复核·实测]**

- **实跑数据**（`deep_qa_suite.gd`，328 断言全绿）：

  ```
  [5-Protag 43Y: heir      ] NW=¥2.48亿 IPO=true Own=11 MS=10/10 Grade=SSS
  [5-Protag 43Y: speculator] NW=¥2.44亿 IPO=true Own=10 MS=10/10 Grade=SSS
  [5-Protag 43Y: tsinghua  ] NW=¥2.47亿 IPO=true Own=9  MS=10/10 Grade=SSS
  [5-Protag 43Y: researcher] NW=¥2.46亿 IPO=true Own=10 MS=10/10 Grade=SSS
  [5-Protag 43Y: comeback  ] NW=¥2.39亿 IPO=true Own=0  MS=10/10 Grade=SSS
  [Monte Carlo 15x10Y = 1,800 months] bankrupt=0 nan_prices=0
  ```

  `run_tests.gd` 的 3 条 43 年路线同样全部 SSS、净值 ¥4.03–6.50 亿、里程碑 10/10。
- **评级公式**（`core/progression_sim.gd:240-257`）：`score = min(45, log10(净值)*5) + 里程碑数*4 + min(15, 自研数*2) + (IPO ? 12 : 0) + min(10, 声望*0.1)`，SSS 门槛 95。
  - 净值 ¥2.39 亿 → 42 分；里程碑 10/10 → 40 分；IPO → 12 分；**合计已达 94 分**，只需 1 分声望即可 SSS。
  - **自研维度上限仅 15 分**，而「里程碑+净值+IPO」已给 94 分 —— 评级对「是否做出好产品」几乎无区分度。
- **护栏缺失**：全仓**没有任何「领先对手倍数」断言**（网页版有 ≤8× 护栏与存活路线数护栏）。测试断言的是 `not bankrupt`、`milestones >= 7/8`、`ipo_completed` —— 即「必须全员成功」。唯一验证破产的用例是把现金强行设为 `-198000`（`deep_qa_suite.gd:270`），**没有任何测试验证「合法但糟糕的策略会失败」**。
- **后果**：平衡被改坏（玩家过强）时测试保持全绿；若有人把难度修回正常，测试反而变红。
- **修复方向**：补一条「落后策略必须失败」的反向用例（低投入 / 不招人 / 不签代理 → 应在 N 月内破产或显著落后）；补「领先对手倍数 ≤ X」的护栏断言；把 `not bankrupt` 从通过条件改为「存活率在 [a, b] 区间」。

### [P1-9] 租赁无退租入口、押金 2× 不可退、当月租金被重复计收 **[已复核]**

- **位置**：`core/estate_sim.gd:117-121`（`deposit = monthly_rent * 2`，文案「入驻押金与首月租金需 ¥」）、`:144`（成功文案「支付押金及首月租金」）；月结扣租 `core/turn_engine.gd:110` + `:114`
- **机制**：签约当月先付 2× 月租（含「首月」），月结又按 `total_monthly_rent` 扣一次 → **租赁当月共付 3 个月租金**。
- **加重问题**：全仓 grep `退租|解约|vacate|release_site|remove_site|放弃` **零命中** —— 玩家**没有任何退出租赁的入口**，押金也**从不退还**（`estate_sim.gd` 无 refund 逻辑）。一旦租入就是永久固定支出，而 `upgrade_site`（`:340-341`）还会把租金 ×1.25。
- **[待确认]**：无退租入口是否为刻意设计（网页版有「分部欠租即关停」机制）。若非刻意，这是玩家无法止损的结构性缺口。
- **修复方向**：`:118` 改为只收押金 `monthly_rent`（首月交给月结）；补退租/解约入口并退还押金。

### [P1-10] 科创股市终端只渲染前 12 只已挂牌个股，第 13 只起永久不可选/不可买卖 **[已复核·数据实算]**

- **位置**：`ui/v2_panels.gd:234` → `for i in range(mini(12, listed.size())):`；`listed` 来自 `StockSim.listed_stocks()`（`core/stock_sim.gd:57-62`，**不设上限**、只按挂牌时间过滤）
- **触发时点（主代理按 `companies_talent.json` 实算累计挂牌数）**：

  | 挂牌批次 | 新增 | 累计 | UI 可见 |
  |---|---|---|---|
  | 1990-12 | +6 | 6 | 6 |
  | 1992-05 | +5 | 11 | 11 |
  | **1996-06** | +5 | **16** | **12** ← 4 只永久不可选 |
  | 2000-05 | +1 | 17 | 12 |
  | 2008-08 | +1 | 18 | 12 |
  | 2013-06 | +1 | 19 | 12 |
  | 2020-04 | +1 | 20 | 12 |

- **后果**：从 **1996 年 6 月到 2026 年终局（43 年中的后 30 年）**，尾部 4–8 只股票在 UI 中**没有行、无法选中、无法买入或卖出**。同时底栏 `v2_panels.gd:296` 显示「已挂牌 %d / %d 股」用的是**真实总数**（如 16/20），与只有 12 行的可见内容不一致。
- **加重因素**：玩家完成 IPO 后 `StockSim.execute_ipo`（`core/stock_sim.gd:205`）用 `state.stocks.insert(0, {...})` 把本公司股票插到**第 0 位**，把原本可见的第 12 只挤到第 13 位 → **可见集反而缩小一只**。
- **修复方向**：去掉 `mini(12, ...)` 硬上限（改分页/虚拟列表），或加排序 + 「显示更多」。

---

# P2

## 测试链与发布链

### [P2-1] 无导出预设、无构建产物、启动脚本依赖被 gitignore 的目录、文档零提及 **[已复核]**
- `godot_v2/export_presets.cfg` **不存在**（旧 `godot/` 目录有），`godot_v2/builds/` 不存在 → **无法产出可分发版本**。
- `launch_zgc_v2.bat` 依赖 `..\.tools\godot\Godot_v4.3-stable_win64.exe`，而 `.tools/` 在 `.gitignore:17` → **新克隆无法启动**。
- `README.md` 与 `package.json` 的全部 scripts **零提及 godot_v2**（README 只讲网页版 remake）。
- 修复方向：补 `export_presets.cfg`；启动脚本改为探测多个 Godot 路径或提示安装；README 增补 v2 章节。

### [P2-2] `deep_ui_e2e.gd` 会覆盖并删除玩家的存档槽 3 **[已复核]**
- `tests/deep_ui_e2e.gd:188` 通过**真实 UI 按钮**保存到槽 3（`user://zgc_v2_slot3.json`，槽位路径定义见 `ui/v2_panels.gd:670`），`:202` 无条件 `DirAccess.remove_absolute(...)` 删除。
- 后果：玩家槽 3 里有真实存档时，跑一次 E2E 就被销毁。
- 修复方向：测试前备份槽 3、跑完恢复；或让测试改用独立路径。

### [P2-3] `render_probe.gd` 恒打印 PASS，且硬编码仓库外绝对路径 **[已复核]**
- `tests/render_probe.gd:3` `const OUT_DIR = "C:/Users/FLY/.gemini/antigravity/brain/.../scratch/shots"`；`:187-188` 无条件 `print("[PASS] …")` + `quit(0)`。
- 后果：它不是测试（零断言）却放在 `tests/` 并报 PASS；换机即失败/污染；写入 23 张 PNG 到别人的 scratch 目录。
- 修复方向：移出 `tests/` 或改为输出到 `user://`；去掉 PASS 文案。

### [P2-4] 测试硬编码 `==` 计数，与本项目已踩 9 次的教训相反 **[已复核]**
- `tests/run_tests.gd:18-26`：`protagonists == 5`、`categories == 20`、`catalog_products == 100`、`landmarks == 22`、`talents == 55`、`stocks == 20`、`era_events == 19`、`milestones == 10`、`city_cols == 36`。
- `tests/deep_qa_suite.gd` 更多：`era_events == 19`（`:196`）、`available_categories == 20`（`:212`）、`listed_stocks == 6 / 11 / 20`（`:80`/`:310`/`:313`）、`company_rankings total == 9 / 31`（`:483`/`:486`）、`catalog size == 6`（`:520`）、`newspapers == 24`（`:330`）、`generic_candidates == 4`（`:400`）、`oem_contracts == 3`（`:549`）、`max_agency_slots == 4 / 6`（`:562`/`:564`）。
- 项目记忆明确写着「扩内容池必 grep 测试硬编码 `length===N`（已踩 9 次，全改 `>=`）」。v2 全部用了 `==`，任何内容扩充都会让套件变红。
- 修复方向：容量类断言改 `>=`，或改为「与 `data/*.json` 实际长度一致」的相对断言。

### [P2-5] 三个面板没有任何「点按钮 → 断言状态」覆盖 **[已复核]**
- 代码支持 15 个 panel_id：`ending / era_event / estate / factory / market / newspaper / npc_event / report / research / rival_interact / rivalry / saves / staff_chat / stocks / talent`（+ `landmark` 抽屉）。
- `deep_ui_e2e.gd` 覆盖：market、research、stocks、rivalry、landmark、saves、newspaper、staff_chat、rival_interact、factory、ending、era_event（自动弹出）。
- **零覆盖**：`estate`、`report`、`npc_event`。`ui_smoke_test.gd:25-27` 虽然 open 了 estate/report，但**只 open 不断言**（该脚本唯一的断言是 `turn_index == 1`）。
- 项目铁律正是「新增 UI 动作必须补『点按钮 → 断言状态与存档』测试」（网页版因此踩过 `respondCompetition` 必崩按钮存在一个月没人发现）。
- 修复方向：为这三个面板补真实按钮点击 + 状态断言。

### [P2-6] 数据生成脚本的输入在仓库外，且 docstring 与实际产出不符 **[已复核]**
- `tools/build-godot-v2-data.py:18-21` 从 `C:\temp\zgcqsl` 与 `C:\Users\FLY\.gemini\antigravity\brain\<uuid>\scratch\zgcqsl_dos_data.json` 读输入 —— **两个路径都不在仓库内**（本机存在，换机或清理临时目录后无法重跑）。
- docstring（`:8`、`:10`）称 `26x32 地形 + 36 地块 + 14 地标`、`24 场事件 + 12 项成就`；实际产出 `36×36 / 43 地块 / 22 地标 / 19 事件`，且 `events_milestones.json` 只有 `events` + `milestones` 两个顶层键，**没有成就字段**（`data_loader.gd:62-64` 也只读这两个）。
- **好消息**：主代理把脚本输出重定向到临时目录重跑，6 个 JSON 与仓库现状**逐字节一致** → 数据未漂移，重跑不会改坏游戏数据。
- 修复方向：把考古输入 JSON 纳入仓库（或写清「不可复现，仅供溯源」）；修正 docstring。

## 经济模拟

### [P2-7] 代理商品的「招标公允价上限」是死代码 **[已复核]**
- `core/market_sim.gd:488`：`fair_ag = mini(sell_price, round(retail_price × 1.25))`，但 `sign_agency`（`:157-171`）创建的代理记录**没有 `retail_price` 字段** → `ag.get("retail_price", ag["sell_price"])` 永远回落，`mini(x, x×1.25) == x`，**上限从未生效**。
- 对照：自研路径的同类上限是生效的（`:494-495` 用已持久化的 `base_price × 1.35`）。
- 后果：玩家把代理售价拉满 `max_price`（= 成本×2）后，招标单按 `sell_price × 1.04~1.12` 成交，注释里「杜绝临时拉满抬价套利」的反套利意图在代理侧落空。
- 修复方向：`ag_rec` 补写 `"retail_price"`（旧存档用 `data.catalog_by_pid` 兜底）。

### [P2-8] 广宣加成被重复计入，实际销量加成显著高于标称 **[已复核]**
- `core/market_sim.gd:364`（`ad_boost` 进入 `category_competition_info` 的品质参数 `(quality+22) × ad_boost`）+ `:367`（`ad_boost` 又直接乘进 `demand_f`）；自研侧 `:431` + `:433` 同理。
- UI 标称（`ui/game_panels.gd:1014,1098`）：报刊 ¥4 千（+18%）/ 大牌 ¥1.2 万（+36%）。而 `total_monthly_ad_spend`（`:81-89`）是**固定金额、与营收无关**。
- 后果：档位 2 的 `comp_factor` 由 0.880 升至 0.985（+11.9%），叠加直接加成 1.36 → **实际需求放大 ≈ ×1.52，标称仅 +36%**；中等以上营收的产品上广告边际收益恒大于边际成本，档位退化为「永远拉满」。
- 修复方向：让 `ad_boost` 只作用一处，或保留双重计入但把文案与档位成本改为按比例。

### [P2-9] UI 展示的「市占」与模拟内部写入的 `market_share_pct` 不是同一个数 **[已复核]**
- 模拟：`core/market_sim.gd:372`（`ag["market_share_pct"] = comp.share_pct`，其 `comp` 的品质参数**含 ad_boost**，`:364`）。
- UI：`ui/game_panels.gd:1059` **重算** `category_competition_info`，品质参数**不含 ad_boost**。
- 后果：广告档位 ≥1 时，玩家看到的市占条与结算依据分叉（档位 0 时两端口径恰好相同）。
- 修复方向：UI 直接读 `ag["market_share_pct"]`（兜底再重算），或让两处品质表达式完全一致。

### [P2-10] `apply_era_choice` 覆盖其他系统写入的 `temp_sales_boost` **[已复核]**
- `core/progression_sim.gd:113-115`：整体覆盖 + 强制 `temp_sales_months = 4`。
- `core/rivalry_sim.gd:70-71`：商业情报用 `maxf` / `maxi` 合并，不覆盖。
- 后果：玩家已买的 +14% 情报加成（3 个月）会被时代抉择**静默清零**并重置为 4 个月；`ev_1990_tight` 选项 0 的 `sales_temp = -0.05` 更会把活跃的正向加成直接改写成 −5% 惩罚。
- 修复方向：改为与 rivalry 同源的合并语义（正向取 `maxf`，持续期取 `maxi`，负向单独记录惩罚层）。

### [P2-11] 时代抉择的现金数额未做年代指数，后期「拿现金」分支近乎无风险 **[已复核]**
- `core/progression_sim.gd:105-107` + `data/events_milestones.json`：全部选项现金为**名义值**，而同场地产价格指数 1984→2024 达 4.8×。
- 数据面：正现金选项合计 **+¥3,608,000**；`ev_2024_agi` 选项 1 单笔 **+¥1,200,000**（≈ 1984 年购买力 ¥25 万 ≈ 开局总现金的 2.5 倍）。
- 后果：拿现金分支相对声望分支明显占优，抉择退化为「永远拿现金」。
- 修复方向：给抉择现金套用与地产一致的年代指数；或提高声望在授信/IPO/销量上的边际权重；或给高声望分支加硬门槛。

### [P2-12] 年度峰会评奖按 11 月末数据结算，12 月才上市的产品拿不到奖 **[已复核]**
- `core/turn_engine.gd:136-140`（日期推进）**早于** `:232`（`evaluate_annual_awards` 调用）；`core/progression_sim.gd:171-172` 要求 `state.month == 12`。
- 后果：评奖实际发生在 **11 月→12 月**那次推进上，判定基准是 11 月末状态；12 月当月上市的自研产品拿不到当年度最佳科技奖。
- 现有单测（`deep_qa_suite.gd:491-497`）直接手工把 `state.month` 设为 12 再调用，**掩盖了这个真实流程下的时点错位**。
- 修复方向：把 `:232` 的调用移到日期推进之前，或改用结算期月份判定。

### [P2-13] 股票卖出盈亏未计入买入端手续费，`stock_realized_profit` 系统性高估 **[已复核]**
- `core/stock_sim.gd:105` 建仓均价用 `gross`（**未含买入费**），而实际扣款是 `total_cost = gross + fee`（`:98-101`）；`:128` 卖出 `pnl = round((price - avg) × n) - fee`（只扣卖出费）。
- 后果：每笔往返少计一次买入手续费。该字段直接喂里程碑 `ms_stock_profit`（阈值 ¥100,000，`progression_sim.gd:143`）与终局评分。
- 修复方向：建仓均价改为含费口径。

### [P2-14] 商品上架/退市播报被两个独立上限截断，43 年内约 25 条播报永久丢失 **[已复核·数据统计]**
- `core/turn_engine.gd:213-229`：循环位于 `turn_index += 1`（`:136`）之后，`unlock_notified < 2`、`retire_notified < 1`。
- **6 款商品 `release_month == 0`**（pid 31 英特 8088 / 55 长城中文 DOS / 58 金山文稿 1.0 / 59 PC 人猿历险 / 61 微机百宝箱 PCT / 63 I-360K 软驱）→ 上架播报**永不触发**（尽管开局即可代理）。
- `retire_month` 冲突 **15 组**（48×6、56×2、58×2、65×2、89×2、91×2、127×2、141×2、155×2、162×2、192×2、240×2、288×2、300×2 …），每月只播 1 条 → **合计丢 25 条**退市播报；`release_month` 同月 >2 的还有 6 组。
- 后果：玩家收不到「英特 8088」等 6 款开局商品的存在通知，也收不到约 25 次停产下架提醒，与 `market_sim.gd:388-401` 实际发生的下架不一致。
- 修复方向：播报循环移到 `turn_index` 自增之前，或改 `release_month <= turn_index` 配 `released_notified` 字典去重；退市播报按月聚合为一条。

### [P2-15] 破产判定可被 10 万股票持仓绕过，且这是唯一破产入口 **[已复核]**
- `core/turn_engine.gd:237-238`：`if state.cash < -200000 and state.stock_portfolio_value() < 100000: state.bankrupt = true`；`stock_portfolio_value()`（`game_state.gd:109-113`）= 持仓股数 × 现价。
- 后果：只要持有 ≥¥10 万股票，**现金跌到 -¥190 万也不会破产**；全仓仅此一处破产判定，无其他兜底。
- **[待确认]**：是否为刻意设计（持仓视为偿付能力）。
- 修复方向：把破产判定改为基于净资产或「现金 + 可变现持仓 < 阈值」。

## 回合 / AI / 事件 / 存档

### [P2-16] 存档写入 `save_version` 但读档从不校验 **[已复核]**
- `core/game_state.gd:4`（`const SAVE_VERSION = 2`）、`:137`（写入）；`from_dict`（`:213-289`）**全程未读取 `save_version`**。
- 变更史：`efedbc5` 引入时为 **1**，`2b2a30e`（2026-12-02「ship V2 Complete」）改为 **2**，属破坏性 schema 变更（新增 stocks / ipo / lawsuits / milestones 等大量字段）。
- 后果：v1 存档会被静默当作 v2 载入，缺失字段全部落默认值 —— 股票组合被清空（`stock_sim.gd:232-233` 重建）、品类市场容量重置、里程碑与累计营收清零，UI 只提示「已载入存档」。
- **风险范围有限**：v2 无导出预设、无构建产物，v1 存档只可能来自开发期构建。
- 修复方向：`from_dict` 首行读版本；`ver > SAVE_VERSION` 拒绝并报错；`ver < SAVE_VERSION` 走显式迁移。

### [P2-17] `state.retired` 无任何写入点，「退休结局」不可达 **[已复核]**
- 定义 `core/game_state.gd:86`、存档 `:208`、读档 `:288`；消费点 `core/turn_engine.gd:87`、`scenes/main.gd:1164/1202/1234/1257`、`ui/game_panels.gd:217`。
- 全仓 grep `state.retired =` / `.retired = true` **零命中**（命中的只有代理商品的 `ag["retired"]`）。
- 后果：4 处分支守卫恒为 false，属未完成功能的残留。
- 修复方向：补齐退休触发条件，或移除字段与全部引用。

### [P2-18] 通用人才池是 16 人固定名单，招聘满后恒为空且无提示 **[已复核]**
- `core/npc_event_sim.gd:9-26`（`GENERIC_POOL_NAMES` 固定 16 个姓名）、`:301-313`（`refresh_generic_candidates` 按**现存员工姓名**剔除，池空则 `generic_candidates = []` 且无任何提示）。
- 注释（`:302`）声称「每月招聘会提供 4 名高忠诚、低月薪普通实用人才」，实现是**一次性 16 人池**。
- 叠加数据面：`companies_talent.json` 中自由职业者仅 20 人，**1984 年 6 人，此后每两年 +1**（1985/1987/…/2011 各 1 人）；35 名传奇需声望 ≥20 或猎头渗透。
- 后果：招满 16 名通用员工后招聘会永久显示为空（除非解雇/退休腾出名字），1985–2005 年间常规人力供给极紧，且玩家得不到任何解释。
- 修复方向：池空时用变体名循环复用，或增加「付费刷新」入口；至少在池空时给出明确文案。

### [P2-19] NPC 事件选项文案中的 `%%` 未被格式化，UI 直接显示「12%%」「18%%」 **[已复核]**
- `core/npc_event_sim.gd:450`（`"…全渠道销量 +12%%！"`）、`:466`（`"主力在研项目进度 +18%%…"`）—— 这两个 `desc` 字符串**没有**附加 `%` 格式化运算符（同文件 `:548`、`:554`、`:571` 都带），因此 `%%` 不会被转义。
- `ui/v2_panels.gd:1128` 原样 `make_label(String(ch.get("desc", "")))` 渲染。
- 后果：访客事件「接受头版深度专访」「引入中科院专家联合攻关」两个选项的说明显示为 `+12%%` / `+18%%`。
- 修复方向：这两处 `%%` 改为单个 `%`。

### [P2-20] 商战 / 员工互动面板用墙钟播种随机 → 读档后重开面板即可重掷 **[已复核]**
- `ui/v2_panels.gd:377`：`rng.seed = state.rng_seed + state.turn_index * 3571 + state.spy_ops_done * 97 + Time.get_ticks_msec()`；`:1163` 员工互动同理。
- 后果：诉讼胜负（`rivalry_sim.gd:129-174`，胜率 0.62~0.98）与技术间谍是否被反咬（`:92`）变成可重掷结果 —— 玩家「读档 → 重开面板」即可换种子。
- **与月结随机的不一致**：月结 RNG 是确定性的（`turn_engine.gd:90` `rng_seed + turn_index*7919 + 17`，`rng_seed`/`turn_index` 均入档），读档后序列可复现；面板级随机却不可复现。
- 修复方向：把面板级 rng 收敛到 `GameState` 上持久化的一次性状态，或进入面板时即结算并写入待展示结果。

### [P2-21] 终局「经营历程」多算 1 年，与「四十三载」自相矛盾 **[已复核]**
- `core/progression_sim.gd:290`：`years_played = max(1, floor(turn_index / 12) + 1)`。完整通关 `turn_index == 516` → **44**。
- `ui/v2_panels.gd:754` 显示「经营历程：2026年12月（共 44 年）」，同回合 `turn_engine.gd:150` 的文案是「1984—2026 完整四十三载」。
- 中途同样偏大 1（`turn_index = 12` 即 1985-01，实际刚满 1 年却显示 2 年）。
- 修复方向：改为由 `(state.year - 1984)` 与 `state.month` 推导。

### [P2-22] `total_profit` 只写不读、`rng_state` 死字段、`_step_rivals` 死代码 **[已复核]**
- `state.total_profit`（`game_state.gd:81`）唯一写入点 `turn_engine.gd:236`（`+= net_delta`，且混入了里程碑奖励/年度奖金/诉讼判赔等非经营项），**全仓无读取点**（`v2_panels.gd:1462` 的 `oc["total_profit"]` 是 OEM 合同自己的字段）。
- `state.rng_state`（`game_state.gd:10`）定义 + 存档 + 读档，**无任何读取点**；真实随机源是 `rng_seed`（这个是对的）。
- `turn_engine.gd:269` `_step_rivals` **无任何调用点**，且实现的是一套过时友商模型（`randi_range(-15000, 48000)`、现金下限 50,000、无产品/地标/声望成长），与实际生效的 `RivalAiSim.step_monthly_rivals` 矛盾。
- 修复方向：删除或明确标注废弃；`total_profit` 若要保留需改为只累加经营项。

### [P2-23] `DataLoader._read_json` 静默降级：数据缺失/损坏时游戏照常启动但内容全空 **[已复核]**
- `core/data_loader.gd:68-79`：JSON 缺失或语法错误 → `push_error` 后返回 `{}` → `categories / landmarks / talents / companies / stocks / events` 全部空数组。
- `create_new_game`（`turn_engine.gd:14/26`）有 `is_empty()` 兜底不会崩，但玩家得到「0 品类 / 0 地标 / 0 友商」的空游戏，只有日志没有面向用户的失败提示。
- 修复方向：`load_all` 汇总校验，缺文件时返回失败标记，`main.gd` 启动时给出明确弹窗。

### [P2-24] 员工在 NPC 事件待决期间被解聘：选项照常扣费但收益丢失，且回执谎报数值 **[代理发现·待确认]**
- `core/npc_event_sim.gd:643-647` 的 `needs_staff` 名单只覆盖 `retain_paid / retain_talk / personal_care / encourage_free`，**不含** `boost_rd / steady_rd / boost_sales / steady_sales`；而 `fire_talent` 在事件挂起期间可从人才面板触发（`pending_npc_event` 只拦「推进回合」）。
- 后果：`:649` 已扣 ¥6,000 / ¥4,500，但 `member` 相关效果全部落空；回执仍按 `int(member.get("tech_skill", 72))` 打印「技术实力提升至 72」。
- 修复方向：把四类 action 一并纳入 `needs_staff`，或扣费前校验员工仍在职，否则全额退款结案。

## 渲染与音频

### [P2-25] 办公室房间热区互相吞并，点击会打开「错误的房间」 **[已复核·自行验算]**
- `scenes/office_interior_view.gd:653-655`（写入不可见热区 `_zone_rects`）+ `:570-577`（`_pick_zone` 先查 pins，再按 `_zone_rects` **插入顺序**取首个命中；插入顺序 = `lab → sales → mgmt → boss → city_table`）。
- **主代理按 `TIER_LAYOUTS`（`:43-51`）归一化坐标自行验算 tier 1**（bg 1366×760）：

  | 吞并方向 | 归一化重叠 | 像素 |
  |---|---|---|
  | lab 吞 mgmt | x 0.04–0.37 × y 0.48–0.52 | 451×30 |
  | lab 吞 boss | x 0.37–0.49 × y 0.48–0.52 | 164×30 |
  | sales 吞 boss | x 0.51–0.67 × y 0.48–0.55 | 219×53 |
  | sales 吞 city_table | x 0.67–0.96 × y 0.48–0.55 | 396×53 |

  与子代理实测值（450×31 / 164×31 / 219×54 / 396×54）吻合。
- **加重因素**：这些热区**不可见** —— 提交 `0e61105` 刚把平面矩形框从画面移除、只留热区。玩家点「总裁室」「中关村沙盘」「协作区」上沿会弹出「研发室/展厅」面板，画面上没有任何提示解释为什么。
- 修复方向：`_zone_rects` 去重叠（裁剪小房间上沿），或 `_pick_zone` 改「面积最小者优先」，或按最近脚点命中。

### [P2-26] 音量偏好完全不持久化，重启后强制恢复 **[已复核]**
- `core/audio_synth.gd:7-9`（`muted`/`sfx_muted`/`bgm_muted` 仅内存）、`:113-127`（三个 `toggle_*` 只改内存变量）；全项目 grep `ConfigFile` **零命中**；`GameState.to_dict()` 不含任何音频字段（这点是对的 —— 音频偏好**没有污染存档**）。
- 后果：玩家点「音乐关/音效关」后退出，下次启动音乐和音效自己响起来。
- 修复方向：用 `ConfigFile` 存 `user://zgc_v2_audio.cfg`（**不要**写进 `GameState`）。

### [P2-27] 窗口尺寸变化后城市地图取景错位 **[已复核代码路径]**
- `scenes/city_map_view.gd:365-375`（`focus_on_grid` 用 `size` 算 `cam_offset`）；全文件**无 `size_changed` / `resized` 连接**（全项目仅 `ui/game_panels.gd:168` 有）。
- `project.godot:16-17` `stretch/mode="canvas_items"` + `stretch/aspect="expand"` → 视口随窗口实时变化。
- 后果：`cam_offset` 不更新，地图中心相对视口平移 (Δw/2, Δh/2)；1920 宽窗口下约右移 277 px，只有「回总部」按钮能救回来。
- **[代理推导·未在真实窗口截图确认]**
- 修复方向：`_ready` 连接 `get_viewport().size_changed`，按当前聚焦格重算 `cam_offset`。

### [P2-28] `focus_on_grid` 的兜底视口高度与项目实际不符 **[已复核]**
- `scenes/city_map_view.gd:367`：兜底 `Vector2(1366.0, 760.0)`；`project.godot:15` `viewport_height=820`。
- 后果：首次取景（控件未完成布局时）比预期低 30 px，与后续用真实 `size` 的取景不一致。
- 修复方向：兜底改 820，或抽成与 `project.godot` 同源的常量。

### [P2-29] 每帧 `StyleBoxFlat` 分配（两个视图各一处） **[已复核代码路径]**
- `scenes/city_map_view.gd:1227`、`scenes/office_interior_view.gd:829` 在**飘字循环内部**调用 `ThemeFactory.make_box(...)`（`theme_factory.gd:326` 每次 `new StyleBoxFlat`）。
- 后果：回合结算后约 2 秒飘字窗口内，60fps 下约 300 次/秒的 StyleBoxFlat 分配 + 圆角网格重建。
- 修复方向：预建 1 个 StyleBoxFlat，每帧只改颜色；或按 ttl 阶段预建 4 档复用。

### [P2-30] `_rebuild_staff_rail` 每次状态同步都全量重建头像节点 **[已复核代码路径]**
- `scenes/office_interior_view.gd:282-356`：每次 `refresh_drawer()` 都 `remove_child` + `queue_free` 全部子节点，再为每名员工新建 VBoxContainer+TextureButton+Label。
- 触发：`scenes/main.gd:1360` `_sync_all_views()` 每次都调；`:884-885` 面板每次 `state_changed` 也调。
- 后果：30 名员工 → 每次状态同步创建/销毁约 92 个节点。**无泄漏**（`remove_child` 与 `queue_free` 配对），但属纯浪费。
- 修复方向：用 staff 列表签名做脏检查，增量更新。

### [P2-31] `_draw_monument_plaza` 是死代码，注释承诺的双螺旋雕塑塔从未渲染 **[已复核]**
- `scenes/city_map_view.gd:1910-1923` 定义，全项目 grep **只有定义处、无调用点**。
- 后果：`a206cf2` 的注释与实景承诺不一致 —— 地标本体会画出来，但雕塑塔/光环永远不出现（`_draw` 里 `:794-802` 只画了地面同心环）。
- 修复方向：在 `bid == 59` 分支调用它，或删掉函数与注释。

### [P2-32] `open_panel` 对未知 `panel_id` 会打开一个空模态框 **[已复核]**
- `ui/game_panels.gd:222-248`：`open_panel` 无条件 `_current_panel = panel_id` → `visible = true` → `refresh()`；而 `refresh()`（`:328-342`）先清空 `_modal_body` 全部子节点，再 `match _current_panel:` **没有 default 分支**。
- 后果：任何写错 id 的调用点都会表现为「点按钮弹出一个空白框（带关闭按钮）」，而不是报错或无反应 —— 这类问题在 UI 上极难定位。
- 当前所有调用点用的都是有效 id（已核对 15 个 panel_id 均存在），故现在不可达。
- 修复方向：`match` 补 `_:` 分支，`push_error` + 关闭面板。

### [P2-33] 置灰机制只覆盖「状态锁」，从不按支付能力置灰 **[已复核]**
- 全仓 `.disabled =` 共 15 处：`game_panels.gd` 6 处（扩建已满级 `:730`、代理已签约 `:1259`、厂商已停产 `:1071`、研发焦点上下限 `:1378`/`:1401`、声望未达挖角门槛 `:1668`）；`v2_panels.gd` 9 处（IPO 资格 `:208`、无持仓 `:342`/`:350`/`:358`、空存档槽 `:695`、报纸翻页边界 `:852`/`:859`、NPC 动作本月已做 `:1260`、无研发员 `:1520`）。
- **没有任何一处的条件包含 `state.cash`** —— 即 UI 从不因为「买不起」而置灰。
- 后果：这正是 P1-2（时代抉择可推入破产）、P1-1（订单补货绕过配额）在 UI 层得以存在的结构性原因：玩家永远看不到「这个操作我付不起」，只能点下去然后被扣成负数。
- 修复方向：为所有花钱动作统一加「现金不足则置灰 + 悬浮提示差额」的辅助函数，而不是每处各写各的。

### [P2-34] 已核验：当前不存在死按钮 **[已复核·负面结论]**
- `UiWidgets.make_icon_button`（`ui/ui_widgets.gd:43-50`）是**不连信号**的工厂函数，主代理核对了全部调用点（`game_panels.gd` 6 处、`v2_panels.gd` 1 处、`main.gd` 9 处、`intro_scroll_overlay.gd` 1 处）—— **每一处都紧接着 `pressed.connect`**。
- 测试套件用到的全部 `.call()` 目标方法均真实存在（见「已核查」章节）。
- 结论：这一类缺陷当前为零，但缺少防回归手段（没有「每个按钮必须连信号」的静态检查）。

### [P2-35] 时代货架签约大厅只渲染前 24 款在售商品，被截掉的是「最老、即将下架」的那几款 **[已复核·数据实算]**
- **位置**：`ui/game_panels.gd:1199` → `for i in range(mini(24, avail.size())):`；`avail` 来自 `MarketSim.available_catalog()`（`core/market_sim.gd:92-114`），排序为 **按 `release_month` 降序**（`:107-113`，新的在前）→ 被截掉的正是最老、shelf-life 最短的那几款。
- **触发窗口（主代理逐 turn 实算在架数）**：峰值 **26 款**（turn 47 = 1987 年 12 月）；超过 24 的只有 **5 个回合：44 / 45 / 46 / 47 / 139**。
- **后果**：turn 44–47 期间 `pid 59 PC 人猿历险` 与 `pid 61 微机百宝箱 PCT`（`release_month=0, retire_month=48`，即 1987-12 下架）在 UI 中完全消失 —— 而 1984 年空态文案恰恰点名「微机百宝箱 PCT」（`game_panels.gd:921`）。玩家在它们**最后 4 个在架月**里无法签约，下月即下架。同时页签标题 `game_panels.gd:892`「时代货架 · 代理签约 (%d)」用的是**真实总数**（26），与 24 张卡不一致。
- **严重度说明**：子代理判为 P1，主代理按「仅影响 516 个回合中的 5 个」下调为 P2。
- **修复方向**：去掉 24 硬上限或加分页；页签计数改为「前 24 / 共 26」。

### [P2-36] 研发面板：新品名称输入框持有焦点时 ESC 无法关闭模态窗 **[已复核]**
- **位置**：`scenes/main.gd:110-112`（`var foc = get_viewport().gui_get_focus_owner(); if foc is LineEdit or foc is TextEdit: return`）**位于** `:115-118` 的 ESC 关闭分支**之前**；输入框本体 `ui/game_panels.gd:1421-1426`（`_rd_name_edit`）。
- **触发条件**：在【研发中心】点一下「自定义新品名称」输入框并输入文字后按 ESC。
- **后果**：ESC 以及 KEY_1/2/3/4/5、Space 全部被吞，模态窗不关闭；而 `_close_btn` 的 tooltip 明确写着「关闭当前窗口 (Esc)」（`game_panels.gd:100`）→ **文案承诺的行为在该状态下失效**。玩家需先点别处让输入框失焦，或点右上角 ✕。
- **修复方向**：把 ESC 分支提到 LineEdit 判断之前；或只在「输入字符类按键」时提前 return。

### [P2-37] 研发投入滑杆标签量程与实际不符（「投入 4 / 10」而单项上限是 8） **[已复核]**
- **位置**：`ui/game_panels.gd:1384`（`bar.max_value = 8.0`）、`:1401`（`b_p.disabled = my_f >= 8`）、`:1405`（标签 `"投入 %d / 10" % my_f`）。
- **后果**：三轴总和恒为 10（`_adjust_focus` 保证），但每行显示「投入 4 / 10」，而单项真实上限是 8 → 玩家会把单项权重误读为「占总预算 10 点中的 4 点」。
- **修复方向**：标签改为「权重 4（单项上限 8）· 三轴合计 10」或直接「/8」。

### [P2-38] 友商名将录只渲染前 16 位传奇，页签却显示真实总数 **[已复核]**
- **位置**：`ui/game_panels.gd:1589`（`range(mini(16, leg_cands.size()))`）vs `:1490`（页签「友商名将录 · 挖角 (%d)」用 `leg_cands.size()`）。
- **数据面**：`companies_talent.json` 中 `legendary=true` 且非 free_agent 共 **35 位**；按 `appear_year` 累计 1984→6、1988→12、**1990→17**、1994→25、2000→35。
- **后果**：`TalentSim.rival_legends()` 会剔除已挖角者（`core/talent_sim.gd:50-52`），因此属「软上限」—— 挖走前 16 位后其余才露出；但玩家**无法优先挑选较弱的那几位**，且页签计数（35）与卡片数（16）长期不一致。
- **修复方向**：加分页或按声望/强度筛选；标签改为「前 16 / 共 N」。

### [P2-39] 里程碑横幅与 Toast 的垂直槽位互相压盖（重叠 26px） **[已复核]**
- **位置**：`scenes/main.gd:994`（横幅可见时 Toast `top_y = 152.0`，占 152–192，见 `:995-996`）vs `:1014-1015`（横幅 wrap `offset_top = 114, offset_bottom = 178`）。
- **触发条件**：同一次推进中同时触发「重大喜讯」横幅（`feature_unlocked` / `landmark_opened` / `research_completed` / `milestone_reached` / `era_complete` / `annual_award`）**且**随后 `_on_advance_month` 又 `_show_toast` 显示月度结算。
- **后果**：两段文字在 152–178 区间**互相叠字**。Toast 已对引导条做了互斥（`:997-998`），但对横幅没做。
- **修复方向**：横幅可见时把 Toast 槽位下移到 182，或让二者共用同一互斥槽位逻辑。

### [P2-40] `_switch_main_view` 里的引导胶囊定位是空操作，与设计注释不符 **[已复核]**
- **位置**：`scenes/main.gd:1119`（`_guide_wrap.anchor_right = 1.0`）vs 创建处 `:757`（`anchor_right` **已经是 1.0**）→ 这行**完全不产生任何效果**。
- **注释承诺**（`:754`）：「公司视图下自动居中于左侧 66% 实景舞台，永不压盖右侧总部中枢」。
- **[待确认]**：公司视图右侧「总部中枢」是 `_draw()` 自绘区域而非独立 Control，**无法静态判定是否真的被压盖**（需实机截图）。
- **修复方向**：若确需 66% 居中，在 `_switch_main_view` 内按视图写 `anchor_right = 0.66`（city 视图恢复 1.0）。

---

# 待确认（需你判定设计意图）

1. **卖场容量是否为硬上限**：容量先被当作「每 SKU 配额」除开（`market_sim.gd:347`），再乘上可达 2.25~2.70 的需求系数（`:368`/`:434`）→ 10 个 SKU、容量 65 时单月总出货可达 ~175 台，是标称容量的 2.7 倍；且 `maxi(1, …)` 保证每个有货 SKU 每月至少出 1 台。注释未声明容量是硬上限还是分配基数。
2. **停产清仓满 2 个月后剩余库存直接核销**：`market_sim.gd:380-386`（`left = mini(left, 2)`）+ `:387-403`（`left <= 0` 时整条代理记录移出，库存价值随之从 `net_worth` 消失）。清仓期销量受 `retire_decay = 0.45` 压制，库存超过 ~6 台即会被整批核销。注释「最多只留 2 个月清仓期，且库存清空即立刻下架退场」有两种读法。
3. **`befriend` 显式绕过 2 个月冷却**：`npc_event_sim.gd:234`（`if state.turn_index - last_t < 2 and action != "befriend"`），而 `rivalry_sim.gd:27-43` 的 `befriend_rival` 没有任何「每月一次」约束。
4. **买断/自建时「用途」被静默替换**：`estate_sim.gd:155-158`、`:259-260` 请求用途不在规划内时静默改用 `allowed[0]`，返回文案不含实际用途。当前 UI 传入的用途恒在允许集合内（`game_panels.gd:710`/`:680`），故现有路径不可达。
5. **开场长卷「点击推进章节」疑似不可用**：`intro_scroll_overlay.gd:251-260` 的 `_gui_input` 被 `:58-61` 的全屏 `bg` ColorRect（`mouse_filter == 0` 即 STOP、`PRESET_FULL_RECT`）挡住，而同层 `top_bar`/`bot_bar`/`_scroll_tex` 都显式设为 IGNORE。**静态推断，headless 无法驱动 GUI 派发（对照实验：注入左键连普通 Button 都点不动）** → 需在真实窗口点一次画面中部确认。
6. **`_finish()` 强制把 BGM 拨回 1984 年**：`intro_scroll_overlay.gd:272-279`。若玩家在 `state != null` 时从开始界面重播开场（`main.gd:894` 的 `restart_requested` 不清空 state），可能出现「1995 年的存档配 1980s 音乐」。跨 `main.gd` 的链条，未单文件证实。
7. **`remove_child()` + `queue_free()` 在节点自身的信号回调里销毁该节点**：`game_panels.gd:333-334`（抽屉）、`:338-340`（模态主体）、`main.gd:1366-1367`（引导条）。刷新链是「按钮 `pressed` → `_notify()` → `refresh()` → `_modal_body.remove_child(ch)` + `ch.queue_free()`」，即**正在发出信号的那个按钮本身**被移出树并释放。子代理担心 Godot 4.3 对已离树节点的 `queue_free()` 走立即释放分支、可能构成 use-after-free。**主代理实跑 `deep_ui_e2e.gd`（62 断言、点击了所有这些按钮）stderr 全空、零脚本错误，未复现**。建议仍改为只 `queue_free()`（或 `call_deferred("queue_free")`）以消除隐患 —— 成本为零。
8. **Tab 快捷键在按钮持有键盘焦点后可能被 `ui_focus_next` 吞掉**：`main.gd:127-129` 用 `_unhandled_key_input` 处理 KEY_TAB；除「下一月」（`:858`）与「+3月」（`:867`）设了 `focus_mode = FOCUS_NONE` 外，其余 HUD 按钮均为默认 FOCUS_ALL，玩家点任一按钮即获得键盘焦点。**注意测试无法覆盖这一风险**：`deep_ui_e2e.gd:34` 的 `_send_key` 是 `_main.call("_unhandled_key_input", ev)` **直调**，绕过了真实输入管线，因此它证明不了「有焦点控件时 Tab 仍可用」。建议给 HUD 导航按钮统一设 `FOCUS_NONE`。

---

# 已核查且确认无缺陷（覆盖度证明）

- **月结结算顺序**：`turn_engine.gd:96`（市场回款）→ `:103`（研发）→ `:106`（股市分红）→ `:114`（固定支出）→ `:237`（破产判定）。收入全部先于扣费入账，**不存在「先扣费导致误判破产」**；法务防火墙费未二次扣钱（`:117` 只并入展示用的 `fixed_cost`）。
- **订单履约 preview/execute 金额口径完全对齐**（`market_sim.gd:250-278` vs `:281-314`）：代理批量折扣、硬件有厂/无厂乘数与 `restock_own_product` 同一公式；UI 展示的「净赚」真实可信。
- **研发侧重归一化无越界**（`operations_sim.gd:74-76`）：任意输入长度都安全，总和恒为 10；`categories.json` 全部品类 `dims[].weight` 实测和均为 10。
- **签约/补货/调价/续约的现金与库存校验**完整，无负现金、无超额扣款；**年代闸门**（未上市/已淘汰禁签）有效。
- **产能计数复位时机正确**（`turn_engine.gd:128-129` 在推进日期前归零）。
- **OEM 合同不可重复领取**（`factory_sim.gd:91` `remove_at`）、`spawn_monthly_oem_contracts` 有去重与 `attempts < 16` 防死循环。
- **股票年度分红每年一次**且当月买入不吃当月息（`stock_sim.gd:279` + `last_buy_turn`）。
- **现金/债务/授信守恒**：加权平均利率两条分支均有定义；`repay_debt` 清债声望有「每年 1 次 + 实质债务 ≥¥10,000」双重闸门。
- **挖角-解雇-重挖声望套利已堵死**（`+3` / `-3` 相抵，`run_tests.gd:169-171` 断言）。
- **诉讼审理不会「无钱删案」**（`rivalry_sim.gd:152-156` 先校验 ¥12,000 再 `remove_at`）；超期未应诉自动判赔有 3 个月预警窗口。
- **商战行动每月一次闸门**（`spy_last_turn_by_op` 入档，读档不重置）。
- **存档字段完整性**：`to_dict()`（`:135-210`）与 `from_dict()`（`:213-289`）逐键比对，70 个字段全部有对应恢复语句；JSON 往返的字典键**全部为字符串**，无 int→string 键类型漂移。
- **时代事件链**：19 个事件全部具备 2 个 choices，`triggered_event_ids` 去重，`is_unlocked` 时间门与事件 `unlock_feature` 一致；era_event 与 npc_event **不会同回合叠加**（`turn_engine.gd:153→155`）；NPC 事件全部提供零成本/低成本逃逸选项，现金不足不会锁死。
- **友商 AI 确实成长**（`rival_ai_sim.gd:182-218` 竞品按月出货计毛利、44 月生命周期淘汰、动态补新品；`:236-269` 每 4 月抢滩空地标）；友商地标与玩家互斥三者闭环一致。
- **数据文件自洽**：100 个 pid 唯一、55 个 talent id 唯一且无重名、20 只股票的 `category_id` 全部有效且 `low ≤ base ≤ high`、22 个地标的 `block_id` 全部可解析、`free_agent` 与 `employer_cid` 零矛盾、品类 id 缺 14 是已知且有测试守护（`run_tests.gd:75-79`）。
- **纹理不重复加载**（`theme_factory.gd:80-88` 先查 `_art_cache`）。
- **音频播放器数量恒定不增长**（`audio_synth.gd:50-63` 只建 2 SFX + 1 BGM，轮转复用）；`_exit_tree` 与 `NOTIFICATION_PREDELETE` 双路径停流；BGM 静音时不白白合成。
- **节点清理无泄漏**（`remove_child` 与 `queue_free` 配对）。
- **读档/切年代后画面会正常刷新**（`main.gd:1105-1106` 重新 `bind` 两个视图；`:1359-1361` 每次状态变更都 `queue_redraw` + `refresh_drawer`）。
- **地标点击命中顺序不是缺陷**：231 对地标矩形中仅 7 对相交，且 `_pick_landmark` 在每个交叠点上命中的必是这两个地标之一（插入顺序即深度序）。
- **所有测试用到的 `.call()` 目标方法均真实存在**（`_select_protagonist` / `_open_ui_panel` / `_switch_main_view` / `_sync_all_views` / `_show_intro_scroll` / `_on_office_zone_clicked` / `_unhandled_key_input` / `_on_advance_month` / `close_panel` / `jump_to_progress` / `_finish`）；所有 `UiWidgets.make_icon_button` 调用点都连了 `pressed` 信号，**未发现死按钮**。
- **数据可复现**：`tools/build-godot-v2-data.py` 输出重定向到临时目录重跑，6 个 JSON 与仓库现状逐字节一致。

---

# 修复优先级建议

| 顺序 | 事项 | 理由 |
|---|---|---|
| 1 | P0-1 测试链错误信号（+ 修 `deep_qa_suite.gd:500-514` 空跑） | 在此之前，任何「测试全绿」都不能作为质量证据 |
| 2 | P1-1 外协配额绕过、P1-2 时代抉择支付能力、P1-10 股市 12 只上限 | 前两条可直接被利用/直接结束游戏；第三条让后 30 年有 4–8 只股票不可交易 |
| 3 | P1-8 难度护栏方向 + P1-9 租赁无退出 | 决定游戏是否还有失败压力与止损手段 |
| 4 | P1-5/6/7 三项性能卡顿 | 每次时代切换与每 5 轮的 80–140 ms 硬卡，肉眼可见 |
| 5 | P2-16 存档版本校验、P2-20 面板随机可重掷 | 存档与随机是「信任基础」，越晚修迁移成本越高 |
| 6 | P2-35/36/38 三条 UI 截断与按键失效 | 玩家直接可感知（点不到 / 按 ESC 关不掉） |
| 7 | 其余 P2 | 按影响面排序即可 |
