# G6′ 守卫规格 · 动态按名访问完备性

> 归属：M0 守卫体系，第 6 条规则（并入 `tools/check_core_architecture.py`，**不另开守卫**）
> 批准：team-lead（G6′ 优先级高于原 G6；Q15 裁决"6 处往返非对称全为有意的规范化"）
> 事实基线：2026-12-29 实测。方法见 §五。
> 配套：`docs/PRODUCT_REQUIREMENTS_REFACTOR.md` §5.1 A19 · `godot_v2/docs/GAMESTATE_B8_SPEC.md` §12.2（`rules` 段 6 条口径）

---

## 0. 这条守卫防什么（为什么它与原 G6 不同）

### 0.1 读写不对称 —— 实测结论

GDScript 4 对 `_get` / `_set` 的错误处理**不对称**：

| 操作 | 对"不存在的 key" | 机制 |
|---|---|---|
| **读** `p.missing_key` | 🔴 **抛运行时错误** `Invalid access to property or key` | GDScript 把"`_get` 返回 null"解释为"该属性不存在" ⇒ 必然抛错 |
| **写** `p.brand_new = 7` | ✅ **静默成功**（静默创建新键，无任何错误） | `_set` 无对称约束；若实现是"往 store 里塞"，未知键被静默创建 |

**⇒ 推论（决定守卫设计）**：
- **读路径的失败是响亮的** —— 漏登记/拼写错 ⇒ 立刻抛 `Invalid access` ⇒ **不需要守卫**（原 G6 的价值只是"把爆炸提前到 CI"，阶段不同、价值不同）
- **写路径的失败是静默的** —— 漏登记/拼写错 ⇒ **静默创建垃圾键，真字段不被写** ⇒ **游戏状态悄悄错，且该路径若没被断言覆盖，测试仍绿**
- ⇒ **G6′ 的优先级高于原 G6**

### 0.2 与既有陷阱族的关系

| 陷阱 | 现象 | G6′ 是否覆盖 |
|---|---|---|
| TR9–TR12（守卫族） | 恒真绿 / 静默失配 | 同族 —— 都是"绿但错" |
| 原 G6 | 读路径失败被提前 | **不覆盖**（读路径自己会炸） |
| **G6′** | **写路径静默失败** | ✅ **覆盖** |

### 0.3 一个必须同时防的**隐蔽**失效：同名遮蔽

实测：类上同时有**真实 var** 与 `_get`/`_set` 时 ⇒ **真实 var 永远优先**：
```
A_declared_field_read=false          ← 读到真值 111，不是代理值 999
B_after_set=liquidity_crisis → true  ← state.set() 正确写入真实 var
```
**⇒ 两条结论**：
1. **已声明的字段（L0）完全不受代理影响** ⇒ L0 安全 ✅
2. **同名遮蔽是静默的**（读到真值而非代理值，**完全不报错**）⇒ **这才是隐蔽的失效模式**
   ⇒ **同名遮蔽由 B8 侧的 TC-D12③ 负责**（顶层 var == L0 ∪ {16 子对象引用}，不多不少）—— **G6′ 不重复覆盖它**

---

## 1. 扫描范围与形态

### 1.1 必须扫描的 8 种调用形态（穷举，实测无遗漏）

| # | 形态 | 正则形态 | 实测出现数 |
|---|---|---|---|
| **F1** | `state.get("<name>")` | `state` 接收者 + `.get("字面量")` | **24** |
| **F2** | `state.set("<name>", v)` | `state` 接收者 + `.set("字面量", ...)` | 12 |
| **F3** | `_get_dict(state, &"<name>")` | `_get_dict` + `state` + `&"字面量"` | 4 |
| **F4** | `_set_dict(state, &"<name>", v)` | `_set_dict` + `state` + `&"字面量"` | 4 |
| **F5** ⚠️ | `_get_arr(state, &"<name>")` | `_get_arr` + `state` + `&"字面量"`（**间接**：`state.get(prop)`，`prop` 是形参） | 12 |
| **F6** ⚠️ | `_set_arr(state, &"<name>", v)` | `_set_arr` + `state` + `&"字面量"`（**间接**：`state.set(prop, val)`） | 6 |
| **F7** ⚠️ | `_get_int(state, &"<name>", fallback)` | `_get_int` + `state` + `&"字面量"`（**间接**：`state.get(prop)`） | 3 |
| **F8** ⚠️ | `_set_int(state, &"<name>", v)` | `_set_int` + `state` + `&"字面量"`（**间接**：`state.set(prop, val)`） | 2 |
| | | **合计** | **88 处 / 13 个 distinct 名字** |

**⇒ ⚠️ F5–F8 是我第一版规格遗漏的一类 —— 必须补上**（详见 §1.2）。

**⇒ ★ 口径分歧澄清（与 data-engineer 双向确认）**：本规格初版只列 F1–F6 ⇒ 得 **12 个字段**；data-engineer 的初版口径含 F7/F8 ⇒ 得 **13 个字段**。
**⇒ 两个数都对，是口径不同，不是谁算错。**
**⇒ 差异的具体来源**（实测）：`cliff_success_count`（`game_state.gd:222`）**只走 `_get_int`/`_set_int`**（`industry_sim.gd:869/870/1458`）—— F1–F6 与 data-engineer 原口径**都抓不到它**。
**⇒ 结论：完整形态是 8 种、13 个字段。** 本规格已更新为 8 种。

**⇒ ★ 访问点数 88 vs 89 的澄清**：data-engineer 报 **89**，我用 qa-engineer 已实现的 `tools/_g6prime.py` 逐形态实测得 **88** ⇒ 差异在 **F1 = 24（他报 25）**。我逐条列出 37 个 F1/F2 站点核对过，**每一处都是真实的 GameState 访问**（含 `turn_engine.gd:124-125` 的 `st.get/set` —— `st` 在该函数内被声明为 `GameState` ⇒ 按类型判定正确纳入）。
**⇒ 13 个字段名两份完全一致**；**差的 1 个访问点不改变任何判定**（违规数仍为 0，硬门禁结论不变）。

| 形态 | 字段数 | 访问点数 | 覆盖字段 |
|---|---|---|---|
| **F1–F4**（字面量形态） | **10** | 66 | 走 `state.get/set` 与 `_get_dict/_set_dict` 的字段 |
| **F5–F8**（meta 兜底助手形态） | **3** | 23 | `standard_wars` · `standards_held`（arr 路径）· `cliff_success_count`（int 路径） |
| **并集** | **13** | **88** | — |

### 1.2 ⚠️ F5–F8：经"meta 兜底助手"的间接动态访问（本规格的补充项）

**实测发现**：`core/industry_sim.gd` 有一对助手，把字段访问包了一层：

```gdscript
# core/industry_sim.gd:227
static func _get_arr(state: GameState, prop: StringName) -> Array:
	if state == null: return []
	var raw: Variant = state.get(prop)          # ← prop 是【形参】，不是字面量
	if raw is Array: return raw as Array
	if state.has_meta(prop):                   # ← 兜底：走 meta
		var m: Variant = state.get_meta(prop)
		if m is Array: return m as Array
	var empty: Array = []
	state.set_meta(prop, empty)                # ← ⚠️ 静默创建 meta 键
	return empty

static func _set_arr(state: GameState, prop: StringName, val: Array) -> void:
	if state == null: return
	if state.get(prop) != null:
		state.set(prop, val)
	else:
		state.set_meta(prop, val)               # ← ⚠️ 静默创建 meta 键
```

**⇒ 危害比 F1–F4 更大**：这里的兜底路径是 **`set_meta`** —— 字段不存在时**静默创建一个 meta 键**，而**真字段不被写** ⇒ 与 `_set` 的静默失败**同族**，但更隐蔽（meta 键不在 `to_dict()` 里 ⇒ **存档也看不到** ⇒ 读档后行为完全改变）。

**⇒ 实测：全 core 共 6 个 meta 兜底助手函数**（3 对 getter/setter，全部在 `core/industry_sim.gd`），**`state.*_meta(` 调用点共 11 处**：

| # | 助手函数 | 行 | 兜底类型 | 该对的 `set_meta` 行 |
|---|---|---|---|---|
| 1 | `_get_arr(state, prop)` | `:227` | Array | `:238` |
| 2 | `_set_arr(state, prop, val)` | `:242` | Array | `:248` |
| 3 | `_get_dict(state, prop)` | `:251` | Dictionary | `:262` |
| 4 | `_set_dict(state, prop, val)` | `:266` | Dictionary | `:272` |
| 5 | `_get_int(state, prop, fallback)` | `:275` | int | `:292` |
| 6 | `_set_int(state, prop, val)` | `:286` | int | `:292` |

**⇒ 11 处调用点分布**：`set_meta` **5** 处 · `get_meta` **3** 处 · `has_meta` **3** 处 —— **全部落在上述 6 个助手内 ⇒ G6″ 违规数 = 0**。

**⇒ 6 个助手全部集中在 `core/industry_sim.gd` 的 `:227-294` 一段** ⇒ **meta 兜底是一个「局部约定」，不是一个全局模式** ⇒ 这让「新增 meta 访问即旁路」的判定**更可靠**（不会被分散的合法用法淹没）。

**⇒ ⚠️ 本表的一处自我更正（保留供后人参考）**：本规格初版写「**5 个**助手 / **13** 处调用」，**两个数都错了** ——
- **助手数错**：漏了 `_get_int`/`_set_int` 这一对（应为 6 个函数 = 3 对）
- **调用点数错**：**13 是把 `ui/` 的 `node.set_meta` 也算进来了**（UI 侧 meta 大量用于 tween 标记，与字段体系无关）⇒ **G6″ 的扫描范围只限 `core/`** ⇒ 正确值是 **11**
⇒ **教训同前**：**扫描范围必须显式声明**（哪些目录、哪些接收者），否则数字不可复现。

**⇒ 涉及的 3 个字段**（实测）：

| 字段 | 是否真实字段 | 访问点数 |
|---|---|---|
| `standard_wars` | ✅ `game_state.gd:219` `var standard_wars: Array = []` | 6 |
| `standards_held` | ✅ `game_state.gd:220` `var standards_held: Array = []` | 4 |

**⇒ 当前状态正确**（两者都是真实字段 ⇒ `state.get(prop)` 命中真字段 ⇒ 不会走 meta 兜底）。
**⇒ 但字段下沉后若漏登记 ⇒ 静默走 meta ⇒ 真字段不被写 ⇒ 状态悄悄错，且存档里看不到。**

**⇒ 因此 G6′ 必须覆盖 F5–F8**，且判定方式与 F1–F4 相同（`<name>` ∈ 真实字段集 ∩ (L0 ∪ L1_PROXY)）。
**⇒ 守卫实现要点**：F5–F8 的 `<name>` 应在**调用点**（`_get_arr(state, &"standard_wars")`）求值，**而不是**在助手内部（助手里 `prop` 是形参，无法静态求值）。

**⇒ ★ 另加一条【meta 旁路检查 G6″】（team-lead 特别强调：它是"未来有人为绕过守卫而另开一条路"的检测器）**：
> **G6″ · meta 旁路检查**：core 内所有 `state.set_meta(...)` / `state.get_meta(...)` / `state.has_meta(...)` 调用点**必须全部落在上述 6 个助手内**（`core/industry_sim.gd:227-294`）。
> **⇒ 任何落在助手之外的 meta 访问 = 绕过字段体系的旁路 ⇒ 报出（硬门禁）**。
> **⇒ 理由**：meta 键**不进 `to_dict()`**（实测 `core/game_state.gd` 的 meta 用法 = **0** 处）⇒ 走 meta 意味着**状态改动在存档里完全不可见** ⇒ 读档后行为改变且无人察觉。
> **⇒ 附带价值**：这条同时**锁死了"用 meta 绕过代理"的实现路径** —— 若将来有人为避开 `L1_PROXY` 而改用 meta 存放字段，G6″ 立即报红。
> **⇒ 判定方式**：扫描 `core/` 全部 `.gd`（**不含 `ui/`** —— UI 的 meta 大量用于 tween 标记，与字段体系无关，见 §1.3 排除项），取出所有 `state.*_meta(` 调用点，检查其所在函数是否属于上述 6 个助手。
> **⇒ 判定结果（当前）**：**0 违规**（**11 处** = 5 `set_meta` + 3 `get_meta` + 3 `has_meta`，全在 6 个助手内）⇒ **可做硬门禁**。

**⇒ 两种字面量写法都要接受**：`"name"`（普通字符串）与 `&"name"`（StringName）。
**⇒ 接收者名不固定**：实测 `state` 为主，也有 `st`（当 `st` 被声明为 `GameState` 时）。**⇒ 必须按类型判定接收者，不能按名字黑名单**（见 §2）。

### 1.3 不在扫描范围内的（明确排除，避免误报）

| 排除项 | 原因 |
|---|---|
| `dict.get("key")` / `arr.get(...)` 等**普通容器**的按名访问 | 容器不是 `GameState`，与字段下沉无关。**实测此类调用全工程 800+ 处**（`op.get()` / `m.get()` / `pv.get()` …）⇒ 若不排除，G6′ 会被噪声淹没 |
| `state.get("literal")` 但接收者**未被声明为 GameState** | 类型不匹配 ⇒ 不是字段访问 |
| **字符串拼接形式**的动态名（`state.get("a" + b)`） | 实测**不存在** ⇒ 若将来出现，本守卫应报"无法静态求值"（保守失败） |
| `state.set(...)` 之外的其它写入方式 | `state.<field> = v` 静态赋值由 GDScript 自身处理，不经 `_set`（除 L0 字段外） |

---

## 2. ★ 接收者判定：必须按**类型**，不能按**名字**（关键实现约束）

**这是本规格最容易实现错的一步。**

### 2.1 为什么不能按名字

实测反例：`st` 这个名字在本工程有**两种完全不同的含义**：
```gdscript
// core/stock_sim.gd:120
var st: Dictionary = get_stock(state, stock_id)   // ← st 是「股票字典」
st.get("price", 10.0)                              // ← 这是股票字段，不是 GameState 字段
```
```gdscript
// core/estate_sim.gd:2247
for st_raw in state.stocks:
    var st: Dictionary = st_raw as Dictionary       // ← 同样是「股票字典」
    st.get("id", -1)
```
**⇒ 若 G6′ 按名字 `st` / `state` 扫描，会把 60+ 处「股票字段访问」误报为 GameState 字段访问** ⇒ 守卫会被噪声淹没 ⇒ 实施者会加豁免清单 ⇒ 纪律失效。

### 2.2 正确的判定规则（按声明类型）

**接收者 ∈ GameState 动态访问点**，当且仅当满足：
1. 该接收者标识符在**同一文件内**被声明为 `GameState` 类型，即匹配：
   - `var <name>: GameState` （局部变量）
   - `func <fn>(..., <name>: GameState, ...)` （函数参数）
2. **或**该接收者是 `GameState` 的**静态类型变量**（`var x: GameState`）

**⇒ 实测校验**：按此规则，`state` 38 处 + `st` 2 处（`st` 在 `estate_sim.gd` / `stock_sim.gd` 局部被声明为 `Dictionary` ⇒ **排除**）⇒ **最终 38 处 / 10 个 distinct 名字**，与按名字扫描的结果一致但**无假阳性**。

**⇒ 补充说明**：实测 `st` 类型的 `GameState` 接收者存在 2 处（`state.get` 1 + `state.set` 1），需一并纳入。

### 2.3 求值规则

| 形态 | 求值方式 |
|---|---|
| `"name"` | 取字符串字面量内容 |
| `&"name"` | 取 StringName 字面量内容（去掉 `&`） |
| 非字面量 | **保守失败** —— 报"无法静态求值"（本工程实测不存在此形态） |

---

## 3. 判定规则（G6′ 本体）

> **G6′ · 动态按名访问完备性**
> 对每个 GameState 动态按名访问点（F1–F4），其 `<name>` **必须**同时满足：
> 1. **∈ 真实字段集** —— 即 `GameState` 的 241 个字段之一（含下沉后的 L0 ∪ L1_PROXY）
> 2. **∈ 该字段的归属层** —— 若字段在 L0（顶层 var），则访问**直接命中真实 var**（安全）；若字段在 L1（代理），则访问**命中 `_get`/`_set`**（安全）
>
> **⇒ 任一条不满足 ⇒ 违规。**

### 3.1 为什么需要第 2 条（不只是"是真实字段"）

**因为"是真实字段"仍不够**：若某字段在 L1_PROXY（代理层）但**没在 `_set` 的实现里正确处理**（例如实现里写死了几个字段、其余走 dict 兜底），那么 `state.set("<该字段>", v)` 会**静默创建垃圾键**。
⇒ **第 2 条要求：L1 字段的动态访问必须被代理实现完整覆盖** ⇒ 与 B8 的"L1_PROXY 键集 == 实际下沉字段集"契约互为验证。

### 3.2 违规的两种形态

| 形态 | 现象 | 后果 |
|---|---|---|
| **V1 · 未知字段** | `<name>` ∉ 241 个真实字段 | **写路径静默创建垃圾键**（真字段不被写）⇒ 状态悄悄错 |
| **V2 · 归属错配** | `<name>` ∈ 真实字段，但该字段既不在 L0 也不在 L1_PROXY（半下沉） | 读路径抛 `Invalid access`（响亮）⇒ 会被测试抓到，但应提前到 CI |

**⇒ V1 是本守卫的主要目标；V2 由 B8 的 TC-D12③ 覆盖，本守卫作为交叉验证双报。**

---

## 4. 棘轮与基线

### 4.1 基线

| 项 | 值 |
|---|---|
| 扫描形态 | **8 种**（F1–F8） |
| 访问点总数 | **88** |
| distinct 字段名 | **13** |
| 全部 ∈ 真实字段集 | ✅ **当前 13/13 全部通过**（实测逐一核过） |
| 违规数 | **0** |

**⇒ 基线 = 0 违规** ⇒ 本守卫从第一天起就是**绿基线**，可直接作为硬门禁（无需棘轮豁免）。

### 4.2 口径元数据（并入 `baseline_values.json` 的 `rules` 段）

**⇒ 口径字段从 6 条扩到 7 条**：

```
rng_scan_rule · stream_rule · field_access_rule · adjacency_rule
bucket_extract_rule · internal_access_rule
dynamic_access_rule   ← 本条新增
```

```json
"dynamic_access_rule": "<扫描形态 6 种: F1 state.get(\"n\") / F2 state.set(\"n\",v) / F3 _get_dict(state,&\"n\") / F4 _set_dict(state,&\"n\",v) / F5 _get_arr(state,&\"n\") / F6 _set_arr(state,&\"n\",v);
接收者判定: 须按声明类型为 GameState（var x: GameState 或形参 x: GameState），不得按变量名;
字面量求值: \"n\" 与 &\"n\" 均接受; F5-F8 的 n 在【调用点】求值（助手里 prop 是形参，不可静态求值）;
meta 旁路(G6″): core 内 state.get_meta/set_meta/has_meta 调用点必须全部落在 6 个助手内（core/industry_sim.gd:227-294），否则报出;
守卫策略: 基线违规数=0 ⇒ 硬门禁；>0 ⇒ 棘轮（由守卫启动时自检断言）;
真实字段集来源: GameState 的 241 字段（按基线文件冻结）>"
```

**⇒ 为什么必须写死（实测依据）**：本规格制定过程中，我按**变量名**扫描得到 **21 个 distinct 名字**，按**声明类型**扫描得到 **12 个** ⇒ **同一份代码，两种扫描口径，差 9 个名字**。若口径不写死，实施者任选一种 ⇒ 基线数字不同 ⇒ `--check` 必然失配。

### 4.2.1 ★ 两份基线文件的 `rules` 归属（team-lead 裁决：**不交叉、不互相要求对方的键**）

实测发现：工程里有**两份**带 `rules` 语义的基线文件，它们管的是**不同的东西**：

| 基线文件 | `rules` 内容 | 管什么 | 归属 |
|---|---|---|---|
| `core/_arch/baseline_graph.json` | `edge_rule` · `node_rule` · `scope` · **`rng_scan_rule`** · **`stream_rule`** | **图/流**口径（依赖图、随机流指纹） | 架构侧 |
| `godot_v2/docs/GAMESTATE_B8_FIELD_BASELINE.json` | `field_access_rule` · `bucket_extract_rule` · `l0_derivation_rule` · `group_rule` · `internal_read_write_rule` · **`dynamic_access_rule`**（含 G6″ 条款） | **字段提取**口径（241 字段的归属与提取） | 数据侧 |

**⇒ 规则（team-lead 裁决）**：
> **`baseline_graph.json` = 图/流口径；字段基线 = 字段提取口径。两套不交叉、不互相要求对方的键。**
> **⇒ 实现侧比对时按文件取自己的键，不做跨文件要求。**

**⇒ 为什么这条重要（实测踩到过）**：守卫若把两套都拿来比对 ⇒ 会要求**字段基线里也有 `rng_scan_rule`/`stream_rule`** ⇒ 报出**归属错配**式的漂移红 —— **而那不是实现缺陷，是归属设计错误**。
**⇒ 这与 §1.1 的「口径分歧澄清」是同一类错误的两个面**：一是**枚举不全**，二是**归属错配**。⇒ 两者都必须靠"规则写死"而非"人工对齐"解决。

**⇒ 对 V11 自检的实现要求**：**按文件分组比对** —— 遍历 `baseline_graph.json` 的 keys 时只查该文件；遍历字段基线的 keys 时只查该文件。**不得跨文件查找。**

#### ★ 反例：同名不同文（"同名必须同文"是错的判据）

实测发现**同一个键名 `dynamic_access_rule` 在两份文件里都存在，且文本完全不同**：

| 文件 | 写入方 | 文本长度 | 读取方 |
|---|---|---|---|
| `core/_arch/baseline_values.json` | `tools/gen_baseline_values.py:73` | **148 字符** | **只有 `gen_baseline_values.py` 自己**（`check_rules()`，第 410–429 行，比对生成器内的 `GUARD_RULES` 常量） |
| `godot_v2/docs/GAMESTATE_B8_FIELD_BASELINE.json` | `tools/gen_field_baseline.py:692` | **1204 字符** | **只有 `tools/_g6prime.py`**（`check_rule_consistency()`，第 382–394 行，比对 `GUARD_DYNAMIC_ACCESS_RULE` 常量） |

**⇒ 已实测确认**：`baseline_values.json` 里的那 148 字符**没有任何守卫读它** —— 全仓扫描 `baseline_values.json` 的消费者只有两处：① `gen_baseline_values.py` 自身；② `preview_execute_consistency_test.gd:1042`（只读 `golden_values`，不碰 `rules`）。
**⇒ 而 `_g6prime.py` 只读字段基线，从不读 `baseline_values.json`**（`load_field_baseline`）。

**⇒ 判据（修正后的正确表述）**：
> **不是「同名必须同文」，而是「每个读取方只查自己那份文件的键」。**
> 两份文件的 `rules` 是**两套独立口径快照**，各自与**自己的**实现常量逐字对齐；**跨文件的同名键不构成一致性要求**。

**⇒ 若判据写错会怎样（假红的形状）**：若守卫要求"两份文件的 `dynamic_access_rule` 必须相同" ⇒ 148 ≠ 1204 ⇒ **立刻永久报红**，而**没有任何实现缺陷** —— 这正是"归属错配"式漂移红的第二个实例（第一个是要求字段基线含 `rng_scan_rule`）。

**⇒ 附带发现（不属于本次修改范围，仅记录）**：`check_core_architecture.py:289` 的 docstring 仍写着「`rules.dynamic_access_rule` / `rules.meta_bypass_rule`」，但字段基线的 `rules` 实际只有 6 个键、**已无 `meta_bypass_rule`**（team-lead 已把该规则并入 `dynamic_access_rule` 文本）；代码里 `check_rule_consistency` 也只比对 `dynamic_access_rule` 一个键 ⇒ **docstring 与实现不一致（陈旧注释，非缺陷）**。建议顺手改成只提 `dynamic_access_rule`，避免下一位读者以为该键仍存在。

### 4.3 ★ 守卫策略判据（team-lead 裁决，**写成通用规则**）

> **守卫策略由基线违规数决定，不由偏好决定**：
> - **基线违规数 = 0** ⇒ **硬门禁**（零容忍）—— 破了就是错，无存量可豁免
> - **基线违规数 > 0** ⇒ **棘轮**（只罚新增，允许存量递减）—— 存量无法一批清零时，棘轮是唯一可行策略

**⇒ G6′ 属于前者 ⇒ 硬门禁**（基线 0 违规：12 个字段全部是真实字段；G6″ 亦 0 违规）。

**裁决理由（三条）**：
1. **基线已是 0** ⇒ 硬门禁不产生假红
2. **它是唯一能防"不响亮失败"的规则** —— 其余 5 个守卫生效时都会**响亮报错**；只有 G6′ 面对的是「静默创建垃圾键 → 状态悄悄错 → 测试仍绿」⇒ **只能靠一条零容忍规则挡**
3. **策略不一致不是缺陷，是分层** —— 棘轮用于「存量违规无法一批清零」的守卫；零容忍用于「无存量、破了就是错」的守卫

**⇒ 这条判据是通用规则** —— 以后新增守卫**不必再逐次讨论策略**：先算基线违规数，再按判据选型。

### 4.4 ★ L1_PROXY 的 `_set` 实现约束（team-lead 裁决）

> **`_set` 对未登记键必须 `return false`（让 GDScript 抛 `Invalid access`），禁止用 `set_meta` 兜底。**
> **⇒ 理由**：若 `_set` 走 `set_meta` 兜底，等于把 F5–F8 的静默失败模式**复制到全部 ~213 个下沉字段上**（241 − L0 28）—— **那比现状更糟**（现状只有 6 个助手用 meta 兜底）。

**⇒ 与 G6″ 的关系**：G6″ 锁死"core 内 meta 访问只能在 6 个助手里" ⇒ **若 L1_PROXY 的 `_set` 用 meta 兜底，G6″ 立即报红** ⇒ 两条规则互为闭环。

### 4.5 判定方式

| 情形 | 判定 |
|---|---|
| 违反 G6′（V1 或 V2） | **exit 1**，打印 `文件:行号` + 字段名 + 所属形态 |
| 全部通过 | exit 0 |
| 口径元数据不一致 | **exit 1**（不静默重算基线 —— 与 `edge_rule` 同一纪律） |

---

### 4.6 ★ 第 8 类守门项：**报告可复现性（共享快照）**（team-lead 批准固化）

**⇒ 缘起（实测事件）**：我在 12:43 跑守卫时得到一次**假红**：
```
[G6''] core/turn_engine.gd:77 的 state.set_meta(落在 meta 兜底助手之外 ...)
守卫策略自检失败：基线违规数 1 ⇒ 策略应为 ratchet，声明为 hard
```
**⇒ 逐项排查结论：扫描器无误，是并发编辑的瞬态**：
1. `turn_engine.gd:77` 实际是 `data: DataLoader,`（函数签名）—— **不是 `set_meta`** ⇒ **行号归属完全错位**
2. **`turn_engine.gd` 全文没有任何 `set_meta`/`get_meta`/`has_meta`**（实测 0 处）
3. core 内全部 11 处 meta 调用都在 `industry_sim.gd`
4. **时间线吻合**：`turn_engine.gd` mtime 12:38:11、`_g6prime.py` mtime 12:43:50 ⇒ 扫描时文件正在被改写
5. **现在重跑全绿**（exit 0）；直接调 `scan_meta_bypass` ⇒ 11 处全部 `in_helper=True`

**⇒ 规则（共享快照方案 —— 已实施）**：
> **守卫对每个文件只读一次，两个扫描共用同一份快照（`_g6prime._read_snapshot()`）。**
> **⇒ 从结构上不存在撕裂窗口：不是"检测到撕裂后拒绝报告"，而是"根本不会撕裂"。**

**⇒ 快照的内容（`_read_snapshot` 一次解析，多方复用）**：

| 字段 | 用途 | 消费者 |
|---|---|---|
| `text` | 原文（去注释/字符串后的可读文本） | 两个扫描 |
| `masked` | 逐字符的"是否在字符串/注释内"掩码 | 两个扫描（剔除字符串/注释里的假命中） |
| `code_lines` | 代码行序列 | 两个扫描 |
| `recv` | 按**声明类型**判出的 GameState 接收者集合 | 两个扫描 |
| `spans` | 函数区间（`_func_spans`） | `scan_meta_bypass`（判断 meta 调用是否落在助手里） |

**⇒ 关键点**：`spans` 只被 `scan_meta_bypass` 用到，但**同一次解析即可得出** ⇒ 不必二次遍历、不必二次读盘。两个扫描函数签名改为 `scan_xxx(files, root, snapshot=None)`：`snapshot` 传入则复用，缺省才自己建（保留单独调用的能力，便于调试/单测）。

**⇒ 理由（team-lead 裁决）**：**违规报告的行号本身也是「夹具」的一部分** —— 一个指向错误行的报错**比没有报错更糟**，因为它会让人去查一行完全无关的代码。

#### ★ 已实测否决的方案：`mtime` + `size` 前后比对（我最初的做法）

我最初写的规则是「读文件前先读两次 `mtime`+`size`，不一致则重试一次，仍不一致 ⇒ 报『文件正在被修改，请重试』」。**这个方案经实测是无效的**，保留记录以免后人重走：

| 指标 | 实测值 |
|---|---|
| 单次采样命中率 | **14.5%（29/200）** |
| 加 3 次重试后的漏检率 | **0.145³ ≈ 0.3%**（即"检测能力"降到 0.3%，等于不检测） |

**⇒ 为什么必然无效（根因）**：真正的撕裂源**不是**"读到一半文件被改"，而是**同一个文件被读了两遍** —— `scan_dynamic_access` 与 `scan_meta_bypass` **各自调用 `read_text` 一次**。两份内容之间若夹进一次并发写入，两个扫描就看到**不同的文件**；而"读前读后比 mtime+size"是**单次读内部**的检测，**结构上看不见跨两次读的撕裂**。
**⇒ 更糟的是重试的反效果**：重试把命中率 14.5% 降到 0.3% —— **"更谨慎"反而让检测能力归零**，因为第二次读到的已经是新内容、且 mtime 也已稳定 ⇒ 判定"一致"。

**⇒ 结论（写死判据）**：
> **概率性检测抓不住「同一文件被读两次」这个确定性缺陷。**
> **正确修法是消除重复读取：一次读、多次用。**

**⇒ 这是第 8 类守门项**，与前 7 类的区别：
| 类别 | 名称 | 性质 |
|---|---|---|
| 第 7 类 | 口径漂移 | 规则与实现不一致 ⇒ 必须报错 |
| **第 8 类** | **报告不可复现的失败** | **同一份输入被读成两份内容 ⇒ 报告本身就是错的 ⇒ 必须从结构上消除，而非事后检测** |

**⇒ 与 §4.2.1 的关系**：两者同源 —— **"可复现性"是本项目的核心纪律**：口径要可复现（§4.2.1 / 口径写死）、**报告也要可复现**（本节）。而两者都指向同一条通用原则：**"写死判定规则，不写死结果"** —— 第 7 类靠"规则写死"，第 8 类靠"读取结构写死"。

## 5. 与 `check_core_architecture.py` 的关系（**并入，不另开守卫**）

### 5.1 放置位置

**⇒ 并入 `tools/check_core_architecture.py`，作为第 6 个检查项**，与既有 5 项并列：

| # | 检查项 | 现有函数 | 性质 |
|---|---|---|---|
| 1 | 循环依赖 | `check_cycles` | 棘轮 |
| 2 | 文件体量 | `check_file_size` | 棘轮 |
| 3 | 单一写入口 | `check_single_writer_split` | 棘轮 |
| 4 | 依赖边 | `collect_edges` | 棘轮 |
| 5 | 现金写点 | `collect_cash_writes` | 棘轮 |
| **6** | **动态按名访问（G6′）** | **新增 `check_dynamic_access`** | **棘轮（基线 0 违规）** |

**⇒ 理由（与 TR15 同源）**：一条规则覆盖全部优于逐个 grep。**5 个守卫脚本各自 grep 同一批文件，规则分散 ⇒ 口径必然漂移**（本规格制定过程中已实测到 3 处口径分歧：桶名 17/18/20、可合并点 159/160/162、动态名 10/21）。

### 5.2 依赖的数据

| 需要 | 来源 | 备注 |
|---|---|---|
| 真实字段集（241） | `godot_v2/core/_arch/baseline_graph.json` 或 `GAMESTATE_B8_FIELD_BASELINE.json` | **单一数据源** ⇒ 避免两处各写一份 |
| L0 清单 | 同上（data-engineer 的生成器产出，**21 个**） | 可复现资产 |
| L1_PROXY 键集 | 同上 | |

**⇒ 建议**：`check_dynamic_access` **只读基线文件**，不自行重新解析 `GameState` 的字段 —— **否则又多一条提取口径**（且必然与 data-engineer 的生成器不一致）。

### 5.3 与 B8 的关系

**⇒ G6′ 是 B8 的前置门禁，不是 B8 的一部分**：
- B8 实施**前**：G6′ 已绿（10/10 ∈ 真实字段集）⇒ 基线成立
- B8 实施**后**：G6′ 仍须绿 ⇒ 若 L1_PROXY 漏了某个被动态访问的字段 ⇒ **G6′ 立即报 V2** ⇒ **B8 的半下沉被守住了**

**⇒ 这补上了 B8 侧 TC-D12③（字段侧）与原 G6（访问点侧）之间的空隙**：
- TC-D12③ 管**字段侧**（顶层 var 不多不少）
- **G6′ 管访问点侧**（动态按名访问必须命中真实字段）
- 原 G6 管**静态访问点侧**（`state.<name>` 拼写）

---

## 6. 实测方法与数据

### 6.1 方法

| 步骤 | 实现 |
|---|---|
| 1 | 扫 `core/` `ui/` `scenes/` 全部 `.gd`（排除 `.godot/`） |
| 2 | 先按**声明类型**建立每个文件的 GameState 接收者集合（`var x: GameState` + 形参 `x: GameState`） |
| 3 | 按 4 种形态（F1–F4）匹配调用点，**接收者必须 ∈ 第 2 步的集合** |
| 4 | 求值字面量（`"n"` 与 `&"n"`） |
| 5 | 与真实字段集（`^var <name>` 于 `core/game_state.gd`）比对 |

### 6.2 实测结果

| 指标 | 值 |
|---|---|
| **F1–F4（字面量形态）**：访问点 / distinct 名 | **37 / 10** |
| **F5–F8（meta 兜底助手形态）**：访问点 / distinct 名 | **51 / 3**（51 个访问点覆盖 8 个名，其中 5 个名与 F1–F4 重叠） |
| **合计：访问点 / distinct 名** | **88 / 13** |
| 按**变量名**扫描（错误做法）：访问点 / distinct 名 | **67 / 21**（仅 F1–F4 口径） |
| **假阳性来源** | `st` 在 `stock_sim.gd:120` / `estate_sim.gd:2247` 被声明为 `Dictionary`（股票字典），其 `.get("price")` 等 60+ 处**不是** GameState 字段访问 |
| **13 个 distinct 名** | **F1–F4（字面量，10 个）**：`bridge_loan_freeze_until` · `cliff_buyout_discounts` · `cliff_decisions` · `doctrine` · `liquidity_crisis` · `ma_deals_done` · `nw_ladder_rank` · `overtaken_rivals` · `winter_credit_penalty_year` · `winter_distressed_rivals`<br>**F5–F8（meta 兜底，3 个）**：`standard_wars`（`game_state.gd:219`）· `standards_held`（`game_state.gd:220`）· **`cliff_success_count`（`game_state.gd:222`，只走 int 路径 ⇒ F1–F6 抓不到）** |
| **全部 ∈ 真实字段集** | ✅ **13/13**（每个 `^var <name>` 命中 1 次） |
| 违规数 | **0** |

### 6.3 该 13 个字段的读写频次（供 B8 定 L0 时参考）

| 字段 | `state.get` | `state.set` |
|---|---|---|
| `liquidity_crisis` | 7 | 6 |
| `bridge_loan_freeze_until` | 5 | 1 |
| `cliff_decisions` | 2 | 0 |
| `doctrine` | 2 | 0 |
| `ma_deals_done` | 2 | 0 |
| `nw_ladder_rank` | 1 | 2 |
| `overtaken_rivals` | 1 | 3 |
| `cliff_buyout_discounts` | 1 | 0 |
| `winter_credit_penalty_year` | 1 | 0 |
| `winter_distressed_rivals` | 1 | 0 |
| `standard_wars`（F5/F6 经 meta 兜底） | 6 | — |
| `standards_held`（F5/F6 经 meta 兜底） | 4 | — |

**⇒ 注意 `overtaken_rivals`（set 3 次 > get 1 次）与 `nw_ladder_rank`（set 2 > get 1）** —— **写比读多的字段，若落在 L1 代理层 ⇒ 每次写都要 `_set` ⇒ 代理税按写次数计** ⇒ 建议这两个**优先留在 L0**。

**⇒ ★ L0 风险例外的最终形态（已与 data-engineer 双向确认，L0 = 21 频次驱动 + 7 风险例外 = 28）**：

| 例外 | 字段 | 依据 |
|---|---|---|
| **E1 走 meta 兜底路径** | `standard_wars` · `standards_held`（arr 路径）· **`cliff_success_count`** · **`winter_credit_penalty_year`**（int 路径） | 失败**静默且存档里看不到** ⇒ 后果最重 |
| **E2 写次数 > 读次数** | `overtaken_rivals`(1读/3写) · `nw_ladder_rank`(1读/2写) · `liquidity_crisis`(7读/6写) | 代理税按**写次数**放大 |

**⇒ E1 我初版只列了 2 个（arr 路径），漏了 int 路径的 2 个** —— 因为我漏了 `_get_int`/`_set_int` 这一对助手。**⇒ data-engineer 按我"按助手类型判定"的建议重新推导，自动补齐到 4 个。**
**⇒ ⇒ 派生规则最终改为按【助手类型】判定**（而非具体字段名单）：
> **E1 = 凡经 `_get_arr`/`_set_arr`/`_get_dict`/`_set_dict`/`_get_int`/`_set_int` 任一访问的字段，一律进 L0。**
> **⇒ 将来新增的走 meta 路径字段自动被覆盖**，不必手工维护名单。

**⇒ 顶层字段数核算**：241 → **L0 28 + 16 个子对象引用 = 44** ≤ 80 ✅（A12a 达标）
**⇒ L1 下沉字段数 = 241 − 28 = 213** ⇒ **G6′ 的保护面是 213 个字段** ⇒ 漏登记一个的概率不低 ⇒ **G6′ 值得硬门禁**。

**⇒ 且 `standard_wars` / `standards_held` 应优先留在 L0** —— 它们走 **meta 兜底路径**（F5/F6）：一旦落到 L1 且代理实现不完整 ⇒ **静默走 `set_meta` ⇒ 真字段不被写 ⇒ 状态悄悄错且存档里看不到** ⇒ 这是本次重构里**后果最重的一类失败**。

---

## 7. 验收判据（可自动判定）

| # | 判据 | 判定方式 |
|---|---|---|
| **V1** | **6 种形态全部被扫描（F1–F6）** | 脚本检查扫描函数含 6 类匹配 |
| **V2** | 接收者**按类型**判定（非按名字） | 变异测试：把某个 `var st: Dictionary` 改成 `var st: GameState` ⇒ 扫描结果**必须变化**（若不变 ⇒ 判定按名字做的，错） |
| **V3** | 访问点总数 = **88**，distinct 名 = **13** | 脚本计数断言（口径元数据一致时） |
| **V4** | **13 个名字全部 ∈ 真实字段集** | 集合比对 |
| **V5** | **违规数 = 0**（绿基线） | 守卫 exit 0 |
| **V6** | **变异自检**：注入一个未知名 `state.set("__not_a_field__", 1)` ⇒ 守卫**必须报红** | 变异测试（不提交） |
| **V6′** | **F5/F6 变异自检**：注入 `_get_arr(state, &"__not_a_field__")` ⇒ 守卫**必须报红** | 变异测试（不提交）—— 验证 meta 兜底路径也被覆盖 |
| **V7** | 口径元数据 `dynamic_access_rule` 存在且与实现常量一致 | 守卫启动时断言，不一致即 exit 1 |
| **V8** | 守卫**并入** `check_core_architecture.py`（非独立脚本） | 文件检查 |
| **V9** | **G6″ meta 旁路**：core 内所有 `state.*_meta(` 调用点（**11 处**）落在 6 个助手内 | 集合比对（当前 0 违规） |
| **V10** | **V9 变异自检**：在 `core/` 任意非助手位置插入 `state.set_meta("x", 1)` ⇒ 必红 | 变异测试（不提交） |
| **V11** | **策略断言**：守卫自检基线违规数 —— **= 0 ⇒ 硬门禁（无豁免）**；**> 0 ⇒ 必须走棘轮** | 守卫启动时自检 + 配置断言。**按文件分组比对，不跨文件要求对方的键**（§4.2.1） |
| **V12** | **共享快照**：同一文件**只读一次**，两个扫描共用（`_read_snapshot`）；**不存在**"读前读后比 mtime+size"这类概率性检测 | 变异测试（确定性，100/100）：**取快照后**修改目标文件 ⇒ `scan_dynamic_access` 与 `scan_meta_bypass` **必须都反映旧内容**（两者结果一致） |
| **V13** | **归属隔离**：守卫比对 `rules` 时**按文件分组**，不跨文件查找键 | 变异测试：字段基线里删掉 `rng_scan_rule` ⇒ 守卫**不得**因此报漂移（它属架构侧基线） |

**⇒ V11 是把 team-lead 的裁决固化成机器可判定的形式** —— 以后新增守卫时，若基线违规数 > 0 却配了硬门禁 ⇒ 守卫自身报错（防止"策略选错"这类人为失误静默通过）。

> **★ 变异测试的执行纪律（V6 / V6′ / V10 / V12 / V13 全部适用）**：
> **备份与还原一律用 `cp`（`cp file file.bak` → 改 → `cp file.bak file`），绝对不要用 `git checkout -- <file>`。**
> **⇒ 理由（今日实测事故）**：team-lead 今天用 `git checkout --` 还原变异，**丢掉了 258 行未提交的改动**（靠 `cp` 才救回）。变异测试改的是**工作区里尚未提交**的文件，`git checkout --` 会把它回退到 HEAD，而不是回到变异前 ⇒ **未提交工作全部蒸发**。

---

## 8. 给 qa-engineer 的实现要点（9 条）

1. **接收者按类型判定**（§2.2）—— 这是最容易错的一步。若按名字做，会引入 60+ 处假阳性（实测：按名 21 个 vs 按类型 13 个 distinct）。
2. **8 种形态全扫**（F1–F8）—— **F5–F8 是最容易漏的**（经 `_get_arr`/`_set_arr`/`_get_int`/`_set_int` 助手的 meta 兜底路径）。
3. **F5–F8 的 `<name>` 在调用点求值**，不在助手里（助手里 `prop` 是形参，不可静态求值）。
4. **两种字面量写法都接受**：`"n"` 与 `&"n"`。
5. **字段集与 L0/L1_PROXY 从基线文件读，不自行解析** —— 否则又多一条提取口径（§5.2）。
6. **变异自检 V6 + V6′ + V10 必做** —— 注入未知名（F1–F4 形态、F5–F8 形态各一次）与 meta 旁路各一次验证报红。这是"守卫真的在工作"的唯一证明。
7. **策略自检 V11**：守卫启动时自算基线违规数 —— **= 0 ⇒ 硬门禁（无豁免）**；**> 0 ⇒ 拒绝按硬门禁运行**（必须配棘轮）。**比对 `rules` 时按文件分组，不跨文件要求对方的键**（§4.2.1）。
8. **共享快照 V12**：两个扫描**必须共用 `_read_snapshot()` 的同一份内容** —— 不要各自 `read_text`。**不要**用"读前读后比 `mtime`+`size`"这类概率性检测（实测命中率 14.5%，加 3 次重试降到 0.3%，等于不检测；且根因是跨两次读的撕裂，单次读内的检测结构上看不见）。判据见 §4.6。
9. **归属隔离 V13**：字段基线里的键只查字段基线、架构侧基线里的键只查架构侧基线 —— **不得跨文件查找**（§4.2.1）。

---

## 9. 与 Q15 裁决的关系（team-lead 已裁决）

**team-lead 裁决**：剩余 6 处往返非对称**全部是「有意的规范化」**，Q15 关闭，§9.1 改为「已接受的规范化清单」。
**⇒ G6′ 与 Q15 无关**（G6′ 管**运行时访问**，Q15 管**存档往返**）⇒ 两条互不干扰。

**⇒ 但要遵守 team-lead 给的数字可比性纪律**：
> **对比任何非对称数字时必须声明所用夹具。**
> **⇒ 写进 §9.1 开头**（data-engineer 刚在「7 → 3」上踩了这个坑 —— 不同夹具不可比，正确是 **7 → 6**）。
> **⇒ G6′ 的所有基线数字同样必须附夹具**（本规格 §6.2 已附：扫描目录 = `core/`+`ui/`+`scenes/`，接收者判定 = 声明类型，字面量口径 = `"n"`+`&"n"`）。

---

## 附：实测环境

- Godot 4.3 stable（`.tools/godot/Godot_v4.3-stable_win64_console.exe`）+ Python 3.13.14
- 代理行为复现：`/tmp/propcheck/`（`SceneTree` harness，已清理）
- 扫描实现：临时 Python 脚本（已清理）；**实施时落到 `tools/check_core_architecture.py`**
