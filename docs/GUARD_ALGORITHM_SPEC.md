# 守卫算法口径规格（交付 qa-engineer）

> 来源：架构师实测脚本原型。**目的是让 qa-engineer 不必重写检测逻辑，也避免口径漂移导致棘轮误报。**
> 关联主文档：`ARCH_REFACTOR_PLAN.md` §1 P1 · §2.7 · §4.0
> 基线数据文件：`godot_v2/core/_arch/baseline_graph.json`（由 B0 生成并提交）

---

## 0. 背景：这个规格为什么存在

本工程出现过一次**「架构体检工具骗人」**的典型事故：

> 初版检测脚本报「core 内循环依赖 0 对」，**结论完全错误**。
> **根因**：脚本用**文件名**作图节点 key（`estate_sim`），而 GDScript 的 `class_name` 是驼峰（`EstateSim`）。
> ⇒ 39 个文件全部因「文件名 ≠ class_name」被 `continue` 跳过 ⇒ **节点集为空** ⇒ 假性「0 环」。
> 改成以 `class_name` 为节点后立即检出真值：**59 对二环 / 1 个 SCC / 最大 SCC 28 模块**。

**教训（务必写进守卫的自检逻辑）**：
1. **节点集为空时必须报错退出，不能返回「0 个环」**——这是最危险的失败模式（静默假阴性）；
2. 基线快照必须记录口径元数据（`edge_rule` / `node_rule` / `strip_*` / `non_dependency_classes`），守卫启动时断言元数据与实现常量一致，不一致即报错退出，**不得静默重算基线**。

---

## 1. 检测对象与范围

| 项 | 值 |
|---|---|
| 扫描范围 | `godot_v2/core/**/*.gd`（含子目录；B0 后会新增 `core/kernel/` `core/domain/` `core/orchestration/` `core/model/` `core/_arch/`） |
| 图节点 | **GDScript 全局 `class_name`**，不是文件名 |
| 不扫描 | `ui/` `scenes/` `tests/`（adapter 层，允许依赖 core 任意层） |

---

## 2. 口径定义（逐条明确，qa-engineer 按此实现）

### 2.1 节点规则 `node_rule = "class_name"`

- 节点 key = 文件中 `^\s*class_name\s+([A-Za-z_]\w*)` 捕获的**类名**（**必须带 `re.M`**）；
- ⚠️ **位置无关**：GDScript 允许 `class_name` 出现在 `extends` **之后**，也允许带前导空白。当前 core + ui 共 87 个声明**恰好全在第 1 行**，因此写错时「今天能工作」—— **这是最危险的潜伏形态**（详见 TR9）；
- **没有 `class_name` 的文件不作为节点**（当前只有 `operating_review.gd`）——它只能被 `preload` 引用，因此不产生 `class_name` 成员访问边；
- **节点集为空 ⇒ 直接报错退出**（exit 2），不得输出「0 环」。

> ⚠️ **不要用文件名做 key，也不要做「文件名 == class_name」的校验后跳过**——那正是本次事故的根因。`estate_sim.gd` 的类名是 `EstateSim`，二者只差大小写。

### 2.2 边规则 `edge_rule = "member"`

**A → B 成立当且仅当**：A 的源码中存在形如 `B.` 的**成员访问**。

```python
EDGE_RE = lambda cls: re.compile(r'\b' + re.escape(cls) + r'\.')
```

- `\b` 前缀确保不会误配 `MyEstateSim.foo`（`y` 是词字符，`\b` 不成立）；
- **包含**：方法调用 `B.foo()`、常量访问 `B.CONST`、静态属性访问 `B.prop`、数组下标 `B.CONST[i]`；
- **不包含**：纯类型标注（见 §2.4）。

### 2.3 剥离规则

| 噪声 | 处理 | 理由 | 实测影响 |
|---|---|---|---|
| **注释**（`#` 到行尾） | **剥离** | 注释里出现的类名不是依赖 | **0 条边差异** |
| **字符串字面量**（`"..."`） | **剥离** | 字符串里的类名不是依赖 | **0 条边差异** |
| `preload("res://...")` 路径 | **不建边** | `preload` 是文件级依赖，不在 `class_name` 成员访问图里 | 由独立的 `check_preload_policy` 负责 |

> **实测结论**：注释与字符串的剥离对结果**零影响**（raw / 去注释 / 去字符串 / 两者都去，四种口径的二环数均为 59）。**仍建议剥离**——它让守卫在人类改动注释或文案时零噪声。
>
> **剥离实现注意**：必须**先剥字符串再剥注释**（否则注释里出现的 `"` 会破坏字符串边界）。或采用按行扫描 + 状态机的方式同时处理。

### 2.4 类型注解边（`edge_rule = "member+type"`）—— **默认不计入基线**

| 问题 | 裁决 |
|---|---|
| `static var _cache: DataLoader = null` 这种**类型标注**算不算依赖边？ | **默认不算**（GDScript 惰性解析，类型标注不构成运行时依赖） |
| 那它为什么重要？ | 它**会扩大 SCC**：全部节点 + 类型注解边 ⇒ 最大 SCC 从 28 扩到 **32**（额外纳入 `agency_career`、`media_review_ext`、`platform_bridge`），但**二环对数不变（59）**。 |
| 是否完全忽略？ | **不能完全忽略**。类型标注边是「L1→L2 反向依赖」的早期信号（如 `GameState` 字段类型引用行为模块）。建议作为**独立的 R2/R3 层级校验边集**，不并入 SCC 基线。 |

**结论**：`baseline_graph.json` 的 `edge_rule` 固定为 `"member"`；类型注解边进另一套检查（层级方向 R2/R3），两者分开报告、分开设基线。

### 2.5 `static var` 声明

- `static var x: SomeClass = null` ⇒ 按 §2.4 归入「类型注解边」，**不计入 member 基线**；
- `static var x = SomeClass.foo()` ⇒ 这是**方法调用**，**计入 member 边**；
- 实测：`core/estate_sim.gd:4` `static var _landmark_data_cache: DataLoader = null` 是 core 内唯一一处 `static var` 类型标注。

### 2.6 `NON_DEPENDENCY_CLASSES`

```python
NON_DEPENDENCY_CLASSES = {"DataLoader", "ThemeFactory", "ArtSheets"}
```

这些是**基础设施类**（数据加载 / 主题工厂 / 素材表），不是行为模块，**不参与 SCC 与二环计算**。

> ⚠️ **排除 `DataLoader` 的代价（必须补偿）**：
> `core/data_loader.gd:87 → EstateSim.category_anchor_price` 是**真实的 R2 违规（L1 不得指向 L2）**，却因 `DataLoader` 被排除出图而**逃过环检测**。
> ⇒ **建议：`DataLoader` 排除出 SCC/环计算，但必须保留在 R2/R3 层级方向校验的节点集内**（两套检查用不同的节点集）。
> 否则这条最干净的反向依赖将长期无人看守。

---

## 3. 算法

1. **建图**：遍历 `core/**/*.gd`，按 §2.1 取 `class_name` 作节点，按 §2.2 取边。
2. **SCC**：Tarjan 强连通分量（**迭代版**，避免 Python 递归深度限制——本工程 39 节点虽不深，但图会增长）。
3. **二环对**：对每对节点 `(A,B)`，若 `A→B` 且 `B→A` 均成立，则记为一对（**无序对，A<B 排序后去重**）。
4. **最大 SCC**：多节点 SCC 中规模最大者。

---

## 4. 棘轮（Ratchet）语义

```
违规集 = 当前检出集 − 基线集
若 违规集非空             → 失败（新增违规），exit != 0
若 |当前检出集| > 基线数   → 失败（计数上升），exit != 0
若 |当前检出集| < 基线数   → 通过，但提示「已修复 N 项，可收紧基线」
```

**基线快照元数据（`core/_arch/baseline_graph.json`）必填字段**：

```json
{
  "edge_rule": "member",
  "node_rule": "class_name",
  "strip_comments": true,
  "strip_string_literals": true,
  "non_dependency_classes": ["DataLoader", "ThemeFactory", "ArtSheets"],
  "scope": "core/**/*.gd",
  "counts": { "files": 39, "nodes": 37, "two_cycle_pairs": 59, "scc_count": 1, "max_scc_size": 28 },
  "two_cycle_pairs": [["business_stories", "turn_engine"], "..."],
  "max_scc": ["business_stories", "..."]
}
```

**启动自检（必须实现）**：

```
若 baseline.edge_rule != GUARD_EDGE_RULE                → 报错退出
若 baseline.node_rule != GUARD_NODE_RULE                → 报错退出
若 baseline.non_dependency_classes != GUARD_NON_DEP     → 报错退出
若 节点集为空                                            → 报错退出（假阴性防护）
```

---

## 5. 自检向量（必须全过）

| # | 输入 | 期望（**均已实测验证**） |
|---|---|---|
| T1 | 当前工程原样 | 二环 **59**、SCC **1**、最大 SCC **28**、节点 **37**、文件 **39** |
| T2 | 把 `core/data_loader.gd:87` 的 `EstateSim.` 改成 `NoSuchClass.` | **完全无变化**（二环 59 / maxSCC 28）—— 因 `data_loader` 不在图内。验证 `NON_DEPENDENCY_CLASSES` 的排除确实生效 |
| T3a | 把 `core/market_sim.gd` 中**全部 31 处** `OperationsSim.` 改为 `Foo.` | 二环 **58**（消除 `market_sim ↔ operations_sim` 这一对）；**最大 SCC 仍为 28**（两者经其他模块仍连通，SCC 未裂） |
| T3b | 把 `core/operations_sim.gd` 中**全部 7 处** `MarketSim.` 改为 `Foo.` | 二环 **58**；最大 SCC 仍 **28** |
| T3c | 双向全断（T3a + T3b 同时做，= B4e + B5-0 完成后） | 二环 **58**；最大 SCC 仍 **28** |
| T4 | 在 `core/` 新增一个只有 `class_name`、无任何引用的文件 | 二环 **59**（不变）；节点 **38**；文件 **40** |
| T5 | 新增文件内写 `EstateSim.era_ops_mult(2000)`（**单向**） | 二环 **仍 59**（单向边不构成二环）—— 但**边集新增 1 条** `new_file → estate_sim`。⚠️ 见 §4.1：**这必须被守卫抓出** |
| T6 | 把 `core/estate_sim.gd` 的 `class_name EstateSim` 改名为 `EstateSimX` | 节点数不变，但 `estate_sim` 的边全部消失 ⇒ 二环**大幅下降** ⇒ 守卫应因「计数下降」**提示收紧基线（不是失败）** |
| T7 | 在 `core/estate_sim.gd` 注释里写 `MarketSim.foo()` | 二环 **59**（不变）——验证**注释剥离**生效 |
| T8 | 在 `core/estate_sim.gd` 字符串里写 `"MarketSim.foo()"` | **差分测试**：剥离实现正确 ⇒ **59**（不变）；剥离有 bug ⇒ **60**（`market_sim → estate_sim` 已存在，字符串造出反向边 ⇒ 多出一对假二环）。**这是 T8 的正确用法：它测的是「差分」，不是绝对值** |
| **T9** | 新增探针文件：`extends RefCounted` + **`class_name` 在第 2 行** + 内含 `EstateSim.era_ops_mult(2000)` | 守卫必须**报红**并指出新增边 `probe → estate_sim`。⚠️ 若 `class_name` 正则无 `re.M`，本用例**静默通过**（边的方向漏检）⇒ **TR9 的守门用例** |
| **T10** | 探针文件内**非限定**调用同 class 兄弟函数 | 依赖分析必须把它识别为**内部依赖**（TR10 的守门用例） |
| **T11** | 在同一行写 **2 个** `EstateSim.xxx()` 调用 | 计数必须记 **2**，不是 1（TR11 的守门用例） |

> **T3 的重要澄清**：一个「无序二环对」只要**任一方向**被完整切断即消失。所以 T3a / T3b / T3c 都得到 58 —— **不需要双向都断**。
> 但 **maxSCC 不变（仍 28）**：`market_sim` 与 `operations_sim` 经由其他模块仍然连通，SCC 不会因此裂开。**不要把「二环数下降」误当作「SCC 已解耦」。**

### 4.1 棘轮必须跟踪「边级新增」，不能只跟踪「二环数」

T5 揭示了一个**必须修正的设计缺陷**：

> 一个新模块**单向**引用 `EstateSim`（`new_file → estate_sim`），
> **二环数不变（59）**，但它**恰恰是 R4 禁止的「新增跨域依赖」**。
> **只棘轮二环数的守卫会完全漏掉它。**

⇒ **守卫必须同时棘轮两个量**：

| 监控量 | 基线 | 违规条件 |
|---|---|---|
| **二环对数** | 59 | 上升 ⇒ 失败 |
| **边总数 / 边集** | 基线边集快照 | **出现基线外的新增边** ⇒ 失败（这才是 T5 的拦截点） |

**建议**：基线快照除 `two_cycle_pairs` 外，再存 **`edges`**（全部有向边对 `[["market_sim","operations_sim"], ...]`）。
判定逻辑：`新增边集 = 当前边集 − 基线边集`；`新增边集非空 ⇒ 失败`（这是 R4 的机器化落实，也是唯一能抓住 T5 的机制）。

> ⚠️ **代价提示**：边级棘轮比二环级严格得多 —— 任何新模块引用任何既有模块都会被拦。
> 这是**正确的**，因为 R4 的本意就是「L2→L2 跨域新增禁止」。但它意味着 B4e / B5-0 / B5a~B5g 这些**有意新增依赖**的批次，必须在同批次内同步更新基线（基线更新是「棘轮收紧」，与「棘轮放松」是两件事，**收紧必须显式、有记录**）。
> **建议**：允许「新增边」但要求在同一 commit 内更新 `baseline_graph.json` 的 `edges`，且更新必须是**纯新增**（不得删除既有边，删除需走「收紧基线」的显式流程）。

---

## 6. 已知陷阱（实现时务必避开）

| # | 陷阱 | 后果 | 对策 |
|---|---|---|---|
| TR1 | **用文件名作节点 key** | 39 文件全被跳过 ⇒ 假性「0 环」 | 用 `class_name`；节点集为空即报错退出 |
| TR2 | 跳过「文件名 ≠ class_name」的文件 | 同 TR1 | 不做这种校验 |
| TR3 | 先剥注释再剥字符串 | 注释里的 `"` 破坏字符串边界 ⇒ 误删代码 | 先剥字符串再剥注释，或用状态机 |
| TR4 | 节点集为空时返回「0 环」并 exit 0 | **CI 假绿** | 空节点集 ⇒ exit 2 + 明确报错 |
| TR5 | 基线元数据与实现口径不一致时静默重算基线 | 棘轮失效，新增违规被「合法化」 | 启动时断言元数据，不一致即退出 |
| TR6 | `preload` 被当作成员访问边 | 与 §2.2 的 `edge_rule` 语义混淆 | `preload` 由独立检查负责 |
| TR7 | 只算「方法调用」而漏掉 `B.CONST` / `B.prop` | 漏边（如 `MarketSim.SALES_CHANNELS`） | 本工程实测：严格（仅方法调用）与宽松（任何成员访问）**结果相同**（均 59 / 28）；**仍应按宽松口径实现**以保证未来稳健 |
| TR8 | 递归版 Tarjan | 图增长后 RecursionError | 迭代版 |
| **TR9** | **`class_name` 正则未带 `re.M`** | `^class_name` 无 `re.M` 时 `^` 只匹配**字符串开头** ⇒ 只认「`class_name` 在第 1 行」的文件。探针文件（`extends RefCounted` + `class_name MutationProbe`）的依赖边**完全不被收集**，守卫却报「通过」 | 用 `^\s*class_name` + `re.M`（**与位置/缩进无关**）。⚠️ 当前代码全部把 `class_name` 放第 1 行，**写错也测不出来** —— 必须靠 mutation 探针验证 |
| **TR10** | **依赖分析只匹配「限定调用」，漏掉同类非限定调用** | GDScript 同 class 内部调用**不写前缀**（`product_max_life(...)`）。用 `Class\.method` 匹配 ⇒ 内部依赖全部漏检 ⇒ 搬运模块后产生**新环** | 依赖闭包用**传递闭包不动点迭代**；「函数可否独立搬出」必须同时检查**限定**与**非限定**两种调用 |
| **TR11** | **行号数 ≠ 调用点数** | 同一行可有多个调用 ⇒ 按行号统计会漏计 | 判定口径统一为「**调用点出现次数**」；行号仅用于定位 |
| **TR12** | **键名口径不一致** | 棘轮基线的键名（脚本文件名去扩展名）与 runner 的套件 `Name` 字段若不一致 ⇒ **同一支探针在本地被放行、在 CI 被阻断（或反之）**。实测：`dominance_probe`（同名）恰好通过，`route_divergence`（`Name` ≠ 文件名）被误阻断 | **纪律：runner 的 `Name` 必须与脚本文件名去扩展名一致**；或基线提供 `_runner_name_map` 反查。**与 TR9/TR10/TR11 同族：跨文件的口径必须写进元数据并在启动时断言** |
| **TR13** | **同文件两个入口的判定逻辑各写一份** | 本地 runner 与 CI 各自实现「已知失败放行 / 新增失败阻断」⇒ 逻辑漂移 ⇒ 同一探针两处判定不同 | **共用同一脚本实现**（`tools/check_probe_ratchet.py`），两处只传不同参数；脚本附 `--self-check` 校验基线自身格式与计数一致性，并进 CI guards job |
| **TR15** | **主守卫缺少「口径自检」** | 实现棘轮的守卫**自身**若不做口径自检，则**测量口径被换掉时棘轮会静默放行** —— 被漏检的违规/边会被记成「已修复」而只进 `improved`，**不 fail**。**失败模式不对称**：口径变宽 ⇒ 误报（安全但吵）；口径**变窄** ⇒ **真实回归被静默掩盖**（危险） |
⇒ **纪律：所有带基线的守卫，必须在比较前断言 `baseline.<口径字段> == GUARD_<同名常量>`，不一致即报错退出（绝不静默重算基线）** |
⇒ **可自动化的自检清单**：`grep -c "GUARD_EDGE_RULE" tools/check_*.py` —— **凡是有基线文件的守卫，这个计数必须 > 0**（建议直接做成 CI 里的一行检查） |
⇒ ⚠️ **元数据只放「用于比对的稳定标识」，描述放注释** —— 否则改一次描述文案就会误触发口径失配（实测：`baseline_graph.json` 的 `edge_rule` 曾是多行描述文本，而另外三个守卫用的是单行紧凑串，如 `"file-path-relative-to-godot-root"`） |
| **TR14** | **跨类 const 转发在未 import 的环境下不可解析** | `const X := OtherClass.CONST` 在项目**尚未 `--import`** 时报 `Parse Error: Could not resolve external class member "X"` ⇒ 首次拉取后直接 `godot -s res://tests/xxx.gd` 会踩到 | **纪律：CI 必须先 `godot --headless --path godot_v2 --import --quit` 再跑任何套件**（`ci.yml` 已是此顺序 ✓）；开发指引写明「首次拉取后先跑一次 `--import`」。⚠️ 与 TR1/TR9 同族：**引擎在 `--import` 阶段才建立全局类注册表**，任何依赖「跨类静态成员解析」的工具或代码都必须考虑这一点 |

---

## 7. 已知答案：期望值（**必须逐条可复现**）

### A. 基线期望值（`edge_rule=member` + `NON_DEPENDENCY_CLASSES` 排除）

| 指标 | 期望值 |
|---|---|
| core `.gd` 文件总数 | **39** |
| 有 `class_name` 的文件 | **38** |
| 无 `class_name` 的文件 | **1**（`operating_review.gd`） |
| `class_name` ≠ 文件名 的文件数 | **38**（全部仅大小写/下划线风格差异） |
| 图节点数（排除 NON_DEPENDENCY_CLASSES 后） | **37** |
| **二环对数** | **59** |
| SCC 数（多节点） | **1** |
| **最大 SCC 规模** | **28** |
| 二环对数（不排除 NON_DEPENDENCY_CLASSES） | **60** |
| 最大 SCC 规模（不排除） | **29** |

### B. 59 对二环完整清单（基线，必须逐条可复现）

| # | 模块 A | 模块 B |
|---|---|---|
| 1 | `business_stories` | `turn_engine` |
| 2 | `capital_short_sim` | `stock_sim` |
| 3 | `domestic_sim_ext` | `estate_sim` |
| 4 | `domestic_sim_ext` | `factory_sim` |
| 5 | `domestic_sim_ext` | `operations_sim` |
| 6 | `domestic_sim_ext` | `silicon_valley_sim` |
| 7 | `domestic_sim_ext` | `turn_engine` |
| 8 | `estate_sim` | `game_state` |
| 9 | `estate_sim` | `industry_sim` |
| 10 | `estate_sim` | `progression_sim` |
| 11 | `estate_sim` | `rival_ai_sim` |
| 12 | `estate_sim` | `rivalry_sim` |
| 13 | `estate_sim` | `silicon_valley_sim` |
| 14 | `estate_sim` | `stock_sim` |
| 15 | `estate_sim` | `trade_contracts` |
| 16 | `exec_brief_sim` | `talent_sim` |
| 17 | `exec_brief_sim` | `turn_engine` |
| 18 | `exec_meeting` | `market_sim` |
| 19 | `exec_meeting` | `operations_sim` |
| 20 | `exec_meeting` | `turn_engine` |
| 21 | `factory_sim` | `operations_sim` |
| 22 | `game_state` | `global_trade_sim` |
| 23 | `game_state` | `industry_sim` |
| 24 | `game_state` | `operations_sim` |
| 25 | `game_state` | `trade_contracts` |
| 26 | `game_state` | `turn_engine` |
| 27 | `global_trade_sim` | `industry_sim` |
| 28 | `global_trade_sim` | `silicon_valley_sim` |
| 29 | `global_trade_sim` | `turn_engine` |
| 30 | `global_trade_sim` | `v38_strategy_sim` |
| 31 | `guide_steps` | `progression_sim` |
| 32 | `industry_sim` | `operations_sim` |
| 33 | `industry_sim` | `progression_sim` |
| 34 | `industry_sim` | `turn_engine` |
| 35 | `market_sim` | `operations_sim` |
| 36 | `market_sim` | `turn_engine` |
| 37 | `npc_event_sim` | `operations_sim` |
| 38 | `npc_event_sim` | `rival_ai_sim` |
| 39 | `npc_event_sim` | `rivalry_sim` |
| 40 | `npc_event_sim` | `talent_sim` |
| 41 | `operations_sim` | `progression_sim` |
| 42 | `operations_sim` | `rival_ai_sim` |
| 43 | `operations_sim` | `rivalry_sim` |
| 44 | `operations_sim` | `v38_strategy_sim` |
| 45 | `progression_sim` | `rival_ai_sim` |
| 46 | `progression_sim` | `rivalry_sim` |
| 47 | `progression_sim` | `stock_sim` |
| 48 | `progression_sim` | `turn_engine` |
| 49 | `quest_sim` | `turn_engine` |
| 50 | `rival_ai_sim` | `rivalry_sim` |
| 51 | `rival_ai_sim` | `turn_engine` |
| 52 | `rivalry_sim` | `talent_sim` |
| 53 | `rivalry_sim` | `turn_engine` |
| 54 | `silicon_valley_sim` | `talent_sim` |
| 55 | `stock_sim` | `turn_engine` |
| 56 | `talent_sim` | `turn_engine` |
| 57 | `talent_sim` | `v38_strategy_sim` |
| 58 | `trade_contracts` | `turn_engine` |
| 59 | `turn_engine` | `v38_strategy_sim` |

### C. 最大 SCC 成员清单（规模 28）

```
business_stories, capital_short_sim, domestic_sim_ext, empire_sim, endgame_chronicle, estate_sim, exec_brief_sim, exec_meeting, factory_sim, game_state, global_trade_sim, guide_steps, industry_sim, market_sim, npc_event_sim, operations_sim, product_legacy, profile_store, progression_sim, quest_sim, rival_ai_sim, rivalry_sim, silicon_valley_sim, stock_sim, talent_sim, trade_contracts, turn_engine, v38_strategy_sim
```

### D. `class_name` ≠ 文件名 的 38 个文件

| 文件名 | class_name |
|---|---|
| `agency_career.gd` | `AgencyCareer` |
| `audio_synth.gd` | `AudioSynth` |
| `business_stories.gd` | `BusinessStories` |
| `capital_short_sim.gd` | `CapitalShortSim` |
| `data_loader.gd` | `DataLoader` |
| `domestic_sim_ext.gd` | `DomesticSimExt` |
| `empire_sim.gd` | `EmpireSim` |
| `endgame_chronicle.gd` | `EndgameChronicle` |
| `estate_sim.gd` | `EstateSim` |
| `exec_brief_sim.gd` | `ExecBriefSim` |
| `exec_meeting.gd` | `ExecMeeting` |
| `factory_sim.gd` | `FactorySim` |
| `game_feel_config.gd` | `GameFeelConfig` |
| `game_state.gd` | `GameState` |
| `global_trade_sim.gd` | `GlobalTradeSim` |
| `guide_steps.gd` | `GuideSteps` |
| `hud_flow_controller.gd` | `HudFlowController` |
| `industry_sim.gd` | `IndustrySim` |
| `market_sim.gd` | `MarketSim` |
| `media_review_ext.gd` | `MediaReviewExt` |
| `notice_flow_controller.gd` | `NoticeFlowController` |
| `npc_event_sim.gd` | `NpcEventSim` |
| `operations_sim.gd` | `OperationsSim` |
| `platform_bridge.gd` | `PlatformBridge` |
| `product_legacy.gd` | `ProductLegacy` |
| `profile_store.gd` | `ProfileStore` |
| `progression_sim.gd` | `ProgressionSim` |
| `quest_sim.gd` | `QuestSim` |
| `rival_ai_sim.gd` | `RivalAiSim` |
| `rivalry_sim.gd` | `RivalrySim` |
| `save_flow_controller.gd` | `SaveFlowController` |
| `silicon_valley_sim.gd` | `SiliconValleySim` |
| `start_flow_controller.gd` | `StartFlowController` |
| `stock_sim.gd` | `StockSim` |
| `talent_sim.gd` | `TalentSim` |
| `trade_contracts.gd` | `TradeContracts` |
| `turn_engine.gd` | `TurnEngine` |
| `v38_strategy_sim.gd` | `V38StrategySim` |

无 `class_name`（必须走 preload，且是 core 内唯一 preload 源）：

```
operating_review.gd
```
---

## 8. 与其他守卫的边界

| 守卫 | 职责 | 状态 |
|---|---|---|
| `check_core_architecture.py` | 本规格：分层 / 环 / 裸写 / 声望直写 / 账桶直写 / 体量 | **已落地并接入 CI**（主理人实现） |
| `check_facade_purity.py` | 转发体必须单行 `return Target.fn(...)`；签名逐参数一致；转发数单调不增 | 待 qa-engineer 实现 |
| `check_numeric_drift.py` | **P0 优先级**。按文件对比**数字字面量集合**（不是全文哈希，否则任何格式化都误报）；允许的差异仅两类：**新增文件**、**被删除文件** | 待 qa-engineer 实现 |
| `check_preload_policy.py` | core 内 `preload` 计数单调不增；`class_name` 全局唯一；`extends` 仅允许 `RefCounted`/`Node` | 待 qa-engineer 实现 |

---

## 9. 交付验收

1. 上述 **T1–T8 自检向量全部通过**；
2. 在**当前工程原样**上运行，输出与 §7 的期望值**逐条一致**；
3. `baseline_graph.json` 含 §4 要求的全部元数据字段，且守卫启动时执行元数据自检；
4. **节点集为空时 exit 2**（不得 exit 0）；
5. 棘轮语义正确：**新增违规 → 非零退出**；**计数下降 → 通过 + 提示收紧基线**；
5b. **T9 / T10 / T11 / T12 / T15 五个守门用例必须实际跑过**（分别对应 TR9 / TR10 / TR11 / TR12 / TR15 —— 这几个陷阱在正常代码上**全都测不出来**，只有探针能暴露）；
6. 接入 `godot_v2/run_all_tests.ps1`（建议置于 `check_inheritance_inversion` 之后），**非零即阻断合并**。
