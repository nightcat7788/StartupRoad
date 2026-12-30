# CI 架构与门禁说明

本文描述 `.github/workflows/ci.yml` **当前实际生效**的结构：job 如何分工、断言预算门禁在
哪一处、25 套测试如何分组、每个守卫是硬门禁还是棘轮、以及**红的时候该看哪个基线、能不能改基线、
谁批准**。

所有数字均取自仓库内文件（已标注来源），不写计划中的内容。

---

## 1. job 分工与门禁语义

`.github/workflows/ci.yml` 有 5 个 job。**前 4 个两两之间没有任何 `needs`，是真并行**；
第 5 个是唯一的汇聚点。

| job | ci.yml 行 | 内容 | `needs` | `timeout-minutes` | 估算耗时 |
|---|---|---|---|---|---|
| `guards` | 20 | 11 个静态 Python 守卫，不启动 Godot、不跑任何套件 | 无 | 10（ci.yml:23） | 纯 Python，本机实测 11 项串行共约 8s |
| `fast` | 75 | 19 套轻量套件 | 无 | 20（ci.yml:78） | 见 §2 |
| `heavy` | 178 | 3 套慢套件 | 无 | 25（ci.yml:181） | 实测 249s ≈ 4.2 min |
| `probes` | 266 | 3 支强制经济探针 | 无 | 15（ci.yml:269） | 实测 120s ≈ 2 min |
| `assertion-gate` | 346 | **唯一的断言预算门禁** | `[fast, heavy, probes]`（ci.yml:350）+ `if: always()`（ci.yml:351） | 10 | 无 Godot，秒级 |

关键路径 ≈ `max(guards, fast, heavy, probes)` + `assertion-gate` ≈ heavy 的 4.2 min 加上
checkout + `--import`，约 5.3 min。

### 为什么拆成 4 个并行 job 而不是 1 个

一个 job 的时长是**该 job 内各套件耗时之和**，不是最大值。若把 3 支探针并进 `heavy`：

```
heavy（含探针）= 177 + 60 + 12 + 120 = 369s ≈ 6.2 min
heavy（不含）   = 177 + 60 + 12       = 249s ≈ 4.2 min
probes          =                     120s ≈ 2.0 min
```

关键路径从约 7.3 min 降到约 5.3 min，省约 2 分钟（ci.yml:255-260 已记录该推导）。
代价是多一次 checkout + `--import`（约 40s），但它与其它 job 并行，不进关键路径。

语义上还有一条理由：探针用**已知失败棘轮**判定（存量经济债务告警不阻断、新增失败必阻断），
与普通套件的硬门禁语义不同。混在一个 job 里，探针转红会连累同 job 的慢套件一起重跑；
拆开后经济探针可独立重跑、独立定位（ci.yml:262-264）。

### 门禁语义：三类判定，互不越权

1. **崩溃类失败 —— 永远阻断，棘轮无权放行。**
   超时 / 缺 `[SUITE_COMPLETE]` 哨兵 / 输出含 `SCRIPT ERROR`·`Parse Error`·`SHADER ERROR`·
   `USER ERROR`·`ERROR:` / 输出含 `ObjectDB instances leaked`。
   判定实现：`tools/ci_suite_verdict.py:99-108`。
2. **断言类失败（exit 非 0）—— 委托已知失败棘轮。**
   `tools/ci_suite_verdict.py:114-142` **不复制**棘轮逻辑，而是 `subprocess` 调用
   `tools/check_probe_ratchet.py`（唯一实现）。棘轮基线：
   `godot_v2/core/_arch/known_probe_failures.json`。基线内 ⇒ `KNOWN_FAIL`（打 `::warning::`
   但不阻断）；失败条数超基线或出现基线外新失败 ⇒ `FAIL`。
3. **断言预算 —— 全仓唯一一处判定。** 见 §1.1。

CI（bash，ci.yml:135）与本地 runner（PowerShell，`godot_v2/run_all_tests.ps1:303-340`）
调用的是**同一个** `tools/ci_suite_verdict.py`。这是刻意的：两个入口各写一份判定逻辑
一旦漂移，就会出现「同一支探针本地放行、CI 阻断」（TR13 类缺陷）。

### 1.1 断言预算门禁（唯一一处）

预算判定**只存在于** `assertion-gate` job（ci.yml:346-383），全仓没有第二处。

它通过 job outputs 读三个上游 job 的断言数并**相加**：

```yaml
needs: [fast, heavy, probes]
if: always()
env:
  FAST_ASSERTIONS:   ${{ needs.fast.outputs.assertions }}    # ci.yml:363
  HEAVY_ASSERTIONS:  ${{ needs.heavy.outputs.assertions }}   # ci.yml:364
  PROBE_ASSERTIONS:  ${{ needs.probes.outputs.assertions }}  # ci.yml:365
```

- 任一上游计数为空 ⇒ `exit 1`（ci.yml:368-372）。`if: always()` 保证即使上游失败本 job 也运行，
  从而给出明确结论，而不是被 GitHub 标成 skipped。
- `total = FAST + HEAVY + PROBE`（ci.yml:373），与
  `godot_v2/perf-baseline.json` 的 `budgets.min_automated_assertions = 16000` 比较（ci.yml:374-382）。

因此判定的一定是**总和**，不存在「每个 job 各自过门禁、但总和不足」的漏洞。

**本地也有同一条门禁**：`godot_v2/run_all_tests.ps1:342-352` 读同一个
`perf-baseline.json` 字段比较 `total_passed`。两处读同一个数，但只有 CI 的那处是
「跨 job 聚合」。

### 1.2 并发与超时

```yaml
concurrency:
  group: ci-${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: true          # ci.yml:11-13
```

同一分支/PR 的新提交会取消旧的未完成运行，避免队列堆积与「旧结果覆盖新结果」。
已完成的运行不受影响。

超时有两层：

- **job 级** `timeout-minutes`：10 / 20 / 25 / 15 / 10（见上表），兜底整个 job。
- **套件级** `SUITE_TIMEOUT_SEC: "600"`（ci.yml:99 / 202 / 290），用 GNU
  `timeout --signal=KILL` 包住每个套件（ci.yml:129 / 216 / 302），退出码 124 由
  `ci_suite_verdict.py:101-102` 判为崩溃类失败。
  **一个卡死的套件不能吃掉整个 job 的预算。**
  `grade_distribution_probe`（实测 177s）不需要单独 job：它在 `heavy` 内，与另外两套之和
  249s 已低于 job 的 25 分钟上限。

### 1.3 合并门禁策略

- **5 个 job 必须全部通过才允许合并。** 没有「允许失败」的 job：连 `KNOWN_FAIL` 也只是把
  「断言类失败」降级为告警，崩溃类失败仍会让对应 job 变红。
- 建议在 GitHub 分支保护中把 `guards` / `fast` / `heavy` / `probes` / `assertion-gate`
  五个 check 全部设为 required。**这一步在仓库外完成，`ci.yml` 无法自证**——若未配置，
  「全绿才能合」只是约定而非强制。
- `assertion-gate` 必须设为 required，否则预算门禁可被绕过（它是唯一判定处）。

---

## 2. 25 套测试的分组

集合来源：CI 侧 ci.yml:104-123（fast）、ci.yml:207-210（heavy）、ci.yml:295-298（probes）；
本地侧 `godot_v2/run_all_tests.ps1:258-284` 的 `$suites`。

**两侧集合必须完全相等**，由 `tools/check_ci_suite_parity.py` 保证（见 §3.3）。
当前实测：`CI_SET == LOCAL_SET == 25`，且均 ≥ 基线下界
`perf-baseline.json` 的 `budgets.min_ci_suites = 25`。

### fast —— 19 套（ci.yml:75-163）

`run_tests` · `deep_qa_suite` · `ui_smoke_test` · `deep_ui_e2e` · `office_layout_test` ·
`audio_suite` · `stage2_anim_test` · `stage3_sim_test` · `p1_regression` ·
`acquisition_balance_test` · `rival_economy_test` · `notice_budget_test` ·
`v37_systems_test` · `preview_execute_consistency_test` · `cash_contract_test` · `v400_empire_test` ·
`v400_map_test` · `v400_product_test` · `compile_shaders`

本地实测断言小计 **5417**（含 `cash_contract_test` 146）。
耗时：**未逐套实测**。`run_all_tests.ps1:259-283` 给每套设了本地墙钟上限（45s 默认，
`deep_qa_suite` 150s、`deep_ui_e2e` 120s、`preview_execute_consistency` 90s），19 套上限之和
为 1080s ≈ 18.0 min；实际耗时远低于上限之和，但这是上限不是实测值。job 的
`timeout-minutes: 20` 高于该上限之和，是兜底而非预期耗时。

### heavy —— 3 套（ci.yml:178-250）

| 套件 | 实测耗时 | 实测断言 |
|---|---|---|
| `grade_distribution_probe` | 177s | 101 |
| `mobile_panels_test` | 60s | 9449 |
| `v38_iteration_test` | 12s | 2159 |
| **小计** | **249s ≈ 4.2 min** | **11709** |

### probes —— 3 套（ci.yml:266-337）

| 套件 | 实测断言 | 当前状态 |
|---|---|---|
| `dominance_probe` | 27 | KNOWN-FAIL（基线 2 项） |
| `route_divergence_probe` | 26 | KNOWN-FAIL（基线 2 项） |
| `midgame_density_probe` | 32 | 全绿（基线 0 项） |
| **小计** | **85**（合计耗时实测 120s ≈ 2 min） | |

### 合计

`5417 + 11709 + 85 = 17211` 断言，25 套。

| 锚点 | 值 | 来源 |
|---|---|---|
| 本地实测全量断言数 | **17211** | `tools/check_ci_suite_parity.py:80` `LOCAL_MEASURED_ASSERTIONS` |
| 预算下限 | **16000** | `godot_v2/perf-baseline.json` `budgets.min_automated_assertions` |
| 预算相对实测的最小比例 | 0.9（`floor(17211 × 0.9) = 15489`） | `tools/check_ci_suite_parity.py:83` `MIN_BUDGET_RATIO` |
| 套件数量下界 | **25** | `godot_v2/perf-baseline.json` `budgets.min_ci_suites` |

**断言计数口径**：`tools/ci_suite_verdict.py:69-76` 取套件输出中**最后一个** `passed=N`。
CI 与本地共用同一实现，因此口径不会两处漂移。

**为什么门禁是「下限」而不是「相等」**：断言数是**环境相关**的。
`mobile_panels_test` 在隔离 APPDATA 下为 9449，复用 APPDATA 时为 9477。
因此确定性判据是「套件集合相等 + 每套 `failed=0` + 退出码」，总断言数只作下限。

### ⚠️ 余量预警：锚点还能再涨约 568 条断言就触线

预算 `16000` 相对新锚点 `17211` 的余量已从 **6.2% 降到 3.3%**：

| 项 | 值 |
|---|---|
| 本地实测锚点 `LOCAL_MEASURED_ASSERTIONS` | 17211 |
| 守卫要求的预算下限 `floor(17211 × 0.9)` | 15489 |
| 当前预算 `min_automated_assertions` | 16000 |
| 预算相对守卫下限的余量 | 511 条（**3.3%**） |
| **锚点还能再涨多少才触线** | **约 568 条**（锚点到 17779 时 `floor(×0.9)` 超过 16000） |

⇒ **再接入约 2 套同量级套件（各约 150 断言）就会触到「预算 < `floor(锚点 × 0.9)`」红线。**

⇒ 触线时的正确处置是**上调预算**（`budgets.min_automated_assertions`），
**不得下调锚点** `LOCAL_MEASURED_ASSERTIONS` —— 下调锚点等于把门禁放松，
这正是 16837 → 17065 那次漂移的成因。

同步锚点时必须一并更新 `check_ci_suite_parity.py:64-79` 的变更记录
与 `perf-baseline.json` 的 `_note_min_assertions`（§2.1 第 6 条）。

### 2.1 新增一套套件的接入清单

新增套件必须**同时**改下列 6 处，漏任何一处都会红或留下假绿。顺序即建议执行顺序。

| # | 文件 / 位置 | 改什么 | 漏掉的后果 |
|---|---|---|---|
| 1 | `godot_v2/tests/<新套件>.gd` | 新建套件脚本，结尾必须打印 `[SUITE_COMPLETE]` 哨兵 | 缺哨兵 ⇒ `ci_suite_verdict.py:103-104` 判崩溃类失败，**棘轮无权放行** |
| 2 | `.github/workflows/ci.yml` 对应 job 的 `for suite in` 列表 | 加一行 `res://tests/<新套件>.gd`，行尾**必须**带续行反斜杠（列表最后一行以 `;` 结尾） | CI 少跑 ⇒ `check_ci_suite_parity.py` 报「本地 runner 有套件但 CI 没跑」 |
| 3 | `godot_v2/run_all_tests.ps1:258-283` 的 `$suites` | 加一条 `@{ Name=...; Script='res://tests/<新套件>.gd'; Timeout=... }` | 本地少跑 ⇒ 同上，反向差集非空 |
| 4 | `godot_v2/perf-baseline.json` 的 `budgets.min_ci_suites` | 25 → 26 | **不会红，但下限被放松**。两侧同步新增时集合相等仍成立，25 的下界对 26 套已失去约束力 |
| 5 | `tools/check_ci_suite_parity.py:80` 的 `LOCAL_MEASURED_ASSERTIONS` | 17211 → 17211 + 新套件断言数 | 锚点不随套件增长 ⇒ 预算下限被算松（**这正是 16837 → 17065 那次漂移的成因**） |
| 6 | `godot_v2/perf-baseline.json` 的 `budgets._note_min_assertions` 与 `_note_min_ci_suites` 两个**注记字段** | 同步套件数与断言锚点（25 套 / 17211 → 26 套 / 新值） | **不会红，而且任何守卫都抓不到** —— 没有任何代码读 `_note_*` 字段。注记停留在旧值会**主动误导**读者 |

> ★ 第 4 / 5 / 6 条是**同一类漂移的三个入口**，只有第 4 条有守卫兜底：
> - 第 4 条（`min_ci_suites`）：`check_ci_suite_parity.py` 会比对集合大小，但**两侧同步新增时集合相等仍成立** ⇒ 只在漏改时红。
> - 第 5 条（`LOCAL_MEASURED_ASSERTIONS`）：守卫只校验「预算 ≥ 锚点 × 0.9」，锚点偏小**不会红**，只会让下限被算松。
> - 第 6 条（`_note_*` 注记）：**零守卫**。实测已发生过一次 —— `_note_min_assertions` 曾停留在「20 套 / 16837」，
>   而实际已是 24 套 / 17065，正是 16837 → 17065 那次锚点漂移**漏改的副本**。
>   ⇒ **改套件数或断言锚点时，必须同时改这两个注记**，只能靠 review 发现。

另外两处**要同步但不影响门禁**：

- `.github/workflows/ci.yml` 对应 job 的 `name:`（如 ci.yml:76 的 `Fast test suites (19 suites)`）
  会变成 `20 suites`。
- 本文档 §2 的分组表、断言小计、锚点表，以及 §5.3 里「`fast` / `heavy` 里的 22 套」。

**归属哪个 job**：按「是否依赖 Godot 渲染 / 运行时长」判断，不按套件名字。
- 纯逻辑 / 契约 / 数据一致性、无渲染依赖、单套耗时在分钟级以内 ⇒ `fast`。
- 蒙特卡洛 / 大规模模拟 / 渲染 / 面板布局 ⇒ `heavy`。
- 以「exit 非 0 表示断言失败」且需要走已知失败棘轮的经济探针 ⇒ `probes`。
  **只有 `probes` 里的套件可以登记进 `known_probe_failures.json`**；
  `fast` / `heavy` 的套件不在棘轮语义内，任何失败都必须修代码（§5.3）。

### 2.2 `godot_v2/tests/` 里的「未注册脚本」是常态，不是异常

`godot_v2/tests/` 下有 **41 个 `.gd`**，但只有 **25 个**注册在 `ci.yml` 与
`run_all_tests.ps1` 里。剩下 16 个是**有意的**：一次性诊断探针、导出工具、
数据探针、被重构掉的历史套件。它们不是回归网的一部分，也不该被注册。

> 注：本节数字随队友增删临时探针而变，写文档时实测为 41 / 25 / 16。
> 探测 §2.3 那个假绿入口时用过的临时脚本（`_probe_err.gd` / `_lead_scr.gd` / `_mut_switch.gd`）
> **一律不应入库** —— 它们零注册、形态像套件（`extends SceneTree` + 哨兵 + `RESULTS:` + `quit(0)`），
> 误加进两侧会**伪造一个通过套件**。这些文件排查后已从磁盘清除。

| 未注册脚本 | 是否已入库 | 用途 |
|---|---|---|
| `render_probe` | 已入库 | 性能基线探针，由 `perf-baseline.json` 的 `probe_script` 单独引用 |
| `export_bgm_wav` | 已入库 | 人工试听用的 BGM 导出工具（非测试） |
| `rival_site_balance_probe` / `postlaunch_audit_probe` / `d10*` / `d8b_ab_probe` / `b1_damp_ab_probe` | 已入库 | 一次性数值诊断探针 |
| `business_stories_test` / `continuity_economy_test` / `exec_delegation_test` / `exec_meeting_test` / `rd_economy_test` | 已入库 | `extends RefCounted`，无 `quit()`，**不是可独立运行的套件**（缺 `SceneTree` 入口） |

⇒ **「`tests/` 下有文件没注册」本身不是问题**。`check_ci_suite_parity.py` 比对的是
「`ci.yml` 提取到的集合」与「`run_all_tests.ps1` 提取到的集合」是否相等，
**不是**「`tests/` 目录里的文件是否都被注册」。这条设计是刻意的：
若改成「目录全量 vs 注册集合」，任何一次临时诊断探针都会让守卫红。

⚠️ **但有一类必须警惕**：形态上像套件（`extends SceneTree` + 打印 `[SUITE_COMPLETE]`
+ 打印 `RESULTS: passed=N` + `quit(0)`）却零注册的脚本。误加进任一侧 ⇒ parity 立刻红
（两侧不等）；两侧同时误加 ⇒ **伪造一个通过套件**。

### 2.3 一个真实的假绿入口：套件自己关掉错误打印

`ci_suite_verdict.py:48-51` 的 `ERROR_RE` 靠**套件输出里的 `ERROR:` / `SCRIPT ERROR` 文本**
判定崩溃类失败。这条判据有一个**已被实测确认的绕过路径**：脚本自己关掉引擎的错误打印。

#### 绕过范围：不止 `push_error`，真实运行时 `SCRIPT ERROR` 也会被完全吞掉

用本机 Godot 4.3 跑 5 个 case 后的实测结论：

| case | 脚本行为 | 输出里有没有 `ERROR:` / `SCRIPT ERROR` | 现有判定器的结论 |
|---|---|---|---|
| A | `push_error("X")`，开关默认 | **有**（`ERROR: X`） | `FAIL` ✔ |
| D | 先 `Engine.print_error_messages = false`，再在**子函数内**访问 `Nil` 成员（真运行时错误） | **完全没有** | **`PASS` ✘ 假绿** |
| E | 同 D，但开关保持默认 | **有**（`SCRIPT ERROR: Invalid access to property or key 'no_such_prop' on a base object of type 'Nil'.`） | `FAIL` ✔ |

CASE D 的真实输出：

```
CASE=D SWITCH_OFF=true
REACHED_AFTER_BOOM_CALL
RESULTS: passed=1 failed=0
[SUITE_COMPLETE]
exit=0
```

喂给现有判定器：

```
VERDICT=PASS
VERDICT_REASON=退出码 0 且无崩溃类问题
exit=0
```

**两个关键放大因素**（这是严重度被低估的原因）：

1. **GDScript 运行时错误不终止执行** —— 错误发生在被调用函数里时，调用方**继续执行**。
   所以套件照样打出 `passed=1 failed=0` + `[SUITE_COMPLETE]` + `exit=0`。
2. **关掉开关后，`push_error` 与运行时错误都不产生**可被 `ERROR_RE` 命中的行 ——
   不是「少报一部分」，是**整体失效**。

**不受影响的只有编译期错误**：Parse Error 在脚本**加载期**就由引擎报出，`_init()` 里的开关
赋值根本没机会执行（探测脚本第一版就踩了这个坑 —— 脚本没跑起来）。

#### 判据必须是「扫源码」，不是「扫输出」

直觉方案是在 `ci_suite_verdict.py` 里加一条「输出含 `print_error_messages` 即判 FAIL」。
**实测无效**：CASE D 的输出里 `print_error_messages` **零命中** —— 开关是在**代码里**设的，
不会打印到输出。扫输出只能抓「有人把开关写进日志」这种没人会做的形态。

⇒ **正确判据是静态扫源码**，且由守卫执行（不在 `ci_suite_verdict.py` 里）。

#### 已落地：`check_preload_policy` 的 R4（硬门禁，不走棘轮）

`tools/check_preload_policy.py:358-375` 新增 R4：

- **扫描范围：全工程 `.gd`**（含 `tests/` 与 `ui/`）—— 套件在 `tests/` 下，
  最危险的绕过点正在那里。基线 `scope` 已由 `core/**/*.gd` 扩大为
  `core/**/*.gd + 全工程 *.gd（R2/R4）`。
- **匹配**：`\bprint_error_messages\b`，**赋值与读取两种形态都拦**
  （`if Engine.print_error_messages: ...` 也能构造条件绕过）。
- **剥离注释与字符串后匹配** ⇒ 零误报（注释或字符串常量里提到该开关不报红）。
- **硬门禁**：不进基线、不走棘轮，命中即红。基线记录 `error_print_switches: 0`。

实测验证：
- 正常路径 PASS（`R4 错误打印开关 0 处命中（硬门禁）`）
- 变异测试：注入 `Engine.print_error_messages = false` 到 `tests/_mut_switch.gd`
  ⇒ 报红并精确定位 `tests/_mut_switch.gd:3`，exit=1
- 零误报：注释与字符串常量里提到该开关 ⇒ 不报红

#### 处置纪律

- **不允许任何脚本设置或读取 `Engine.print_error_messages`**，由 R4 硬门禁拦。
- 若将来确实需要静默某个引擎报错：**改判定口径**（例如让 `ERROR_RE` 增加一条独立信号），
  **不要**放宽 `ERROR_RE`，也**不要**关打印 —— 关打印等于把整条崩溃类判据一起关掉。
- `cash_contract_test` 实测输出只有 `WARNING:` 行（`push_warning`）——
  `WARNING:` 不在 `ERROR_RE` 的匹配范围内，**不构成绕过**，无需处置。

---

## 3. 守卫清单：策略类型与基线位置

CI 的 `guards` job（ci.yml:20-69）按顺序跑 11 项，**全部无条件执行**，没有任何
`if (Test-Path)` 式的静默跳过。

| # | 守卫 | ci.yml 行 | 策略 | 基线文件 | 可否改基线 |
|---|---|---|---|---|---|
| 1 | `validate_data.py` | 34 | 硬门禁 | 无基线（口径写死在脚本内） | 不适用 |
| 2 | `check_ui_tokens.py` | 37 | 硬门禁 | 无基线（必需 token / 入口行数预算写死在脚本内） | 不适用 |
| 3 | `check_inheritance_inversion.py godot_v2` | 40 | 硬门禁 | 无基线 | 不适用 |
| 4 | `check_core_architecture.py godot_v2` | 43 | **前 5 项棘轮** + **G6′ 硬门禁** | `godot_v2/core/_arch/baseline_graph.json`（边集/违规集）+ `godot_v2/docs/GAMESTATE_B8_FIELD_BASELINE.json`（G6′ 字段与规则） | `--write-baseline`，需 review |
| 5 | `check_numeric_drift.py godot_v2` | 48 | 棘轮 | `godot_v2/core/_arch/baseline_numeric.json` | `--write-baseline`，需 review |
| 6 | `check_facade_purity.py godot_v2` | 52 | 棘轮 | `godot_v2/core/_arch/baseline_facade.json` | `--write-baseline`，需 review |
| 7 | `check_preload_policy.py godot_v2` | 56 | R1 棘轮；R2/R3/R4 硬门禁（R4 = 禁止 `Engine.print_error_messages`，见 §2.3） | `godot_v2/core/_arch/baseline_preload.json`（`scope` = `core/**/*.gd + 全工程 *.gd（R2/R4）`） | `--write-baseline`，需 review；**R4 不进基线** |
| 8 | `gen_baseline_values.py godot_v2 --check` | 60 | 硬门禁（基准值须可复现） | `godot_v2/core/_arch/baseline_values.json` | `--write-baseline`，需 review |
| 9 | `check_ci_suite_parity.py` | 63 | 硬门禁 | `godot_v2/perf-baseline.json`（`budgets.min_automated_assertions` / `budgets.min_ci_suites`）+ 脚本内 `LOCAL_MEASURED_ASSERTIONS` | 改 `perf-baseline.json` 两个字段或脚本常量，需 review |
| 10 | `check_probe_ratchet.py --self-check` | 66 | 基线自检 | `godot_v2/core/_arch/known_probe_failures.json` | 见 §5 |
| 11 | `update_source_manifest.py --check` | 69 | 硬门禁 | `SOURCE_MANIFEST.json`（仓库根） | 不带 `--check` 即重新生成，需 review |

### 3.1 硬门禁 vs 棘轮

- **硬门禁**：任何违规即失败，基线违规数为 0。
- **棘轮（ratchet）**：只罚**新增**。存量违规记在基线里，不阻断；新增违规/新增依赖边/计数上升即阻断；
  数量下降记为 improved。
- 策略由**基线违规数**决定，不由偏好决定：`=0 ⇒ 硬门禁；>0 ⇒ 棘轮`。
  `tools/_g6prime.py:397-409` 的 `check_strategy()` 会自算基线违规数并与基线声明的策略比对，
  不一致即失败。

`check_core_architecture.py` 的第 6 项（G6′ 动态按名访问完备性）是**硬门禁**，
因为它是本工程唯一「不响亮」的失败模式：写路径对未知键静默成功（不报错、真字段未被写、
状态悄悄错、测试仍绿），meta 兜底键不进 `to_dict()`，存档里看不到。
实现：`tools/check_core_architecture.py:280-326`，策略声明在
`GAMESTATE_B8_FIELD_BASELINE.json` 的 `guard_strategy.meta_bypass_expected_strategy = "hard"`。

### 3.2 口径元数据纪律（禁止静默重算）

`baseline_graph.json` / `baseline_numeric.json` / `baseline_facade.json` /
`baseline_preload.json` / `baseline_values.json` 都记录了口径元数据
（`edge_rule` / `node_rule` / `scope` 等）。守卫启动时断言其与实现常量**逐字一致**，
不一致即报错退出（`tools/check_core_architecture.py:329-352` 等）。

原因：口径变窄会**漏报**——那些「实际仍存在但不再被检出」的违规会被记成「已修复」。
所以口径变更必须显式 `--write-baseline` 并在 review 中核对基线 diff，不得顺手重算。

### 3.3 `check_ci_suite_parity.py` —— 防「全绿幻觉」

历史问题：原始 CI 只跑 9 套，断言预算被压到 2225 ⇒ 「删掉一半测试」CI 发现不了，绿灯是假的。

本守卫在四个方向同时设卡（`tools/check_ci_suite_parity.py`）：

1. **集合相等（不是包含）**：`CI_SET == LOCAL_SET`，双向差集都必须为空（第 131-147 行）。
   少跑一套或多跑一套都直接失败。
2. **跨 job 收集**：扫描**整个 `ci.yml` 文本**提取 `res://tests/*.gd`（第 90-97 行），
   不按 job 切分，因此套件分布在 fast / heavy / probes 任意 job 都能被收齐。
3. **套件数量下界**：`len(CI_SET)` 与 `len(LOCAL_SET)` 都必须 ≥
   `budgets.min_ci_suites`（第 149-176 行）。堵住「两边写法同时变化 ⇒ 正则都只匹配到同一个
   非空子集 ⇒ 集合相等成立 ⇒ 恒真通过」这一档假绿。
4. **预算不得被悄悄下调**：`min_automated_assertions ≥ LOCAL_MEASURED_ASSERTIONS × 0.9`
   （第 178-190 行）。堵住「把预算改小让 CI 变绿」这条路。

守卫缺失（`ci.yml` / `run_all_tests.ps1` / `perf-baseline.json` 任一不存在）**即失败**
（第 119-125 行），不静默跳过。

被两处调用：CI 的 `guards` job（ci.yml:63）与本地
`godot_v2/run_all_tests.ps1:157-169`（**缺失即 `exit 1`**，无 `Test-Path` 包裹）。

### 3.4 本地 runner 与 CI guards 的差异（如实记录）

1. **`run_all_tests.ps1` 的守卫前置是硬短路**：任一守卫 exit 非 0 即 `exit 1`
   （`run_all_tests.ps1:8-17` / `130-140` / `142-152` / `157-169` / `171-253`）。
   此时 **25 套 Godot 套件一套都不会跑**——`--import` 在第 255-256 行，位于全部守卫之后。
   ⇒ **守卫红的时候，「断言全绿」是空的**。
2. **本地前置比 CI guards 少 1 项、且有静默跳过风险**：
   - 本地**没有** `update_source_manifest.py --check`（清单完整性只在 CI 的 `guards` 与
     pre-commit 里守）。`check_probe_ratchet.py --self-check` 已补入本地
     （`run_all_tests.ps1:243-253`），因为棘轮决定「哪些探针失败可以放行」，
     基线腐化必须本地也能发现，而不是推上去才红。
   - 本地除 parity 外的守卫都用 `if (Test-Path $xxx)` 包裹（第 8、131、143、174、188、201、214、228、244 行），
     守卫脚本缺失时**静默跳过**。CI 侧无此问题（11 项无条件执行）。
     ⚠️ 这与 §3 开头「全部无条件执行」的纪律不一致，属于**已知缺口**：
     本地少一个守卫脚本不会报错，只有 CI 会红。
   - 只有 parity 守卫是「缺失即失败」（第 158-161 行）。
3. **本地门禁是「跑完再判定」，CI 是「跑之前先聚合」**：两边读同一个
   `perf-baseline.json` 字段，但只有 CI 的 `assertion-gate` 是跨 job 聚合（§1.1）。

---

## 4. 失败处置速查表

> 先看 job 名定位大类：`guards` ⇒ §4.1；`fast` / `heavy` / `probes` ⇒ §4.2；`assertion-gate` ⇒ §4.3。

### 4.1 `guards` job 红

| 失败的步骤 | 看哪个文件 | 能否改基线 | 谁批准 / 处置 |
|---|---|---|---|
| `validate_data.py` | 报错点名的 `godot_v2/data/*.json` | 无基线 | 改数据即改玩家可见内容，须按数值变更流程走 |
| `check_ui_tokens.py` | 报错点名的 `godot_v2/ui/**` | 无基线 | 视觉 token 变更须设计侧确认 |
| `check_inheritance_inversion.py` | 报错点名的父/子脚本 | 无基线 | 只能改代码（父类不得调用子类方法） |
| `check_core_architecture.py`（前 5 项） | `godot_v2/core/_arch/baseline_graph.json` | 可，`--write-baseline` | **禁止为让 CI 变绿而重算**；须 review 基线 diff，确认是拆分批次的正常产物 |
| `check_core_architecture.py`（G6′） | `godot_v2/docs/GAMESTATE_B8_FIELD_BASELINE.json` 的 `guard_strategy` / `fields` | 字段基线可由 `tools/gen_field_baseline.py` 重生成；**策略字段不得改** | 策略由基线违规数决定（=0 ⇒ hard）。改 `meta_bypass_expected_strategy` 会被 `check_strategy()` 判失败 |
| `check_numeric_drift.py` | `godot_v2/core/_arch/baseline_numeric.json` | 可，`--write-baseline` | 本轮硬约束是「禁止改玩家可见数值」⇒ **基线变更等于数值变更，须单独授权** |
| `check_facade_purity.py` | `godot_v2/core/_arch/baseline_facade.json` | 可，`--write-baseline` | 转发体只允许退役不允许新增；新增须在 review 中确认退役计划 |
| `check_preload_policy.py` | `godot_v2/core/_arch/baseline_preload.json` | R1 可（棘轮只许降）；R2/R3/R4 无基线可改 | R2（`class_name` 重名）/ R3（`extends` 白名单）/ R4（错误打印开关）只能改代码。**R4 报红时不要放宽 `ERROR_RE`** —— 关打印等于把整条崩溃类判据一起关掉（§2.3） |
| `gen_baseline_values.py --check` | `godot_v2/core/_arch/baseline_values.json` | 可，`--write-baseline` | 基准值变更意味着 preview 算法变了，须确认是预期变更 |
| `check_ci_suite_parity.py` | `.github/workflows/ci.yml` + `godot_v2/run_all_tests.ps1` + `godot_v2/perf-baseline.json` | 可改 `min_ci_suites` / `min_automated_assertions` / `LOCAL_MEASURED_ASSERTIONS` | **套件集合变更必须两侧同步**。只改预算或锚点属于「让 CI 变绿」，须 review |
| `check_probe_ratchet.py --self-check` | `godot_v2/core/_arch/known_probe_failures.json` | 见 §5 | 基线腐化（`failed_count` 与 `known_failures` 条数不符、条目过短）⇒ 修基线格式 |
| `update_source_manifest.py --check` | `SOURCE_MANIFEST.json` | 可，不带 `--check` 重新生成 | 文件清单漂移，通常是多人并行改动未落定 ⇒ **等改动落定后统一重生成一次**，不要逐次追加 |

> **当前实测**：11 项中 10 项 PASS，`update_source_manifest.py --check` 为 RED
> （文件数 580 无变化，仅若干已跟踪文件哈希变了，属于多人并行改动未落定）。
> 应在全部改动落定后统一执行一次 `python tools/update_source_manifest.py` 重新生成，
> 不要逐次追加。
>
> ⚠️ **本表里 `changed` 清单的另一个盲区**：`update_source_manifest.py` 用
> `git ls-files` 取文件集，**未跟踪文件不在里面**。因此新增文件（如本文件
> `docs/CI_ARCHITECTURE.md`、`godot_v2/core/ledger_buckets.gd`）在 `git add` 之前
> **不会**出现在 `changed` 里 —— 落 commit 后 manifest 才因它们变红。
> ⇒ 正确顺序：**先 `git add` 全部新文件 → 再 `python tools/update_source_manifest.py`
> → 再 `git add SOURCE_MANIFEST.json` → commit**。

### 4.2 `fast` / `heavy` / `probes` job 红

先在日志里找 `VERDICT_REASON=` 那一行，它决定属于哪一类：

| `VERDICT_REASON` | 类别 | 看哪里 | 能否靠改基线放行 |
|---|---|---|---|
| `套件超时（墙钟上限触发）` | 崩溃类 | 该套件日志；CI 上限 `SUITE_TIMEOUT_SEC=600`，本地上限见 `run_all_tests.ps1:259-282` | **不能**。棘轮无权放行 |
| `缺少 [SUITE_COMPLETE] 哨兵` | 崩溃类 | 套件未跑到结尾（崩溃/提前退出） | **不能** |
| `输出含脚本/解析/着色器/引擎错误` | 崩溃类 | 报错点名的脚本 | **不能** |
| `输出含 ObjectDB instances leaked` | 崩溃类 | 该套件 teardown | **不能**。泄漏检查是长期防回归守卫，不得白名单 |
| `VERDICT=KNOWN_FAIL` + `OK <probe>: N/M 已知失败，无新增` | 断言类，基线内 | `godot_v2/core/_arch/known_probe_failures.json` | 已是放行状态，打 `::warning::`；**修好一条就从基线移除一条** |
| `VERDICT=FAIL` + `BLOCK <probe>: 不在已知失败基线里（仅 probes job 的套件可登记为已知债务），任何失败都必须修代码` | 断言类，**套件不在棘轮语义内** | 报错点名的套件脚本本身 | **不能**。这是 `fast` / `heavy` 套件断言失败的标准形态——它们**不是探针**，任何失败都必须修代码，不得登记为债务 |
| `VERDICT=FAIL` + `BLOCK <probe>: 实际失败 N / 基线 M，新增 K` | 断言类，超基线 | `known_probe_failures.json` | **不得靠调高 `failed_count` 放行**。新增失败必须修代码；确属无法在本轮修复的，走 §5 登记流程 |
| `棘轮脚本缺失` / `棘轮调用失败` | 基础设施 | `tools/check_probe_ratchet.py` | **不能**。守卫缺失必须失败 |

> **判定顺序**：崩溃类（超时 / 缺哨兵 / 脚本错误 / 对象泄漏）**永远**先判且**棘轮无权放行**；
> 只有「exit 非 0 且无崩溃类问题」才进棘轮。因此看到 `不在已知失败基线里` 或
> `实际失败 N / 基线 M` 时，说明套件**跑完了**，问题是断言不通过，而不是套件挂了。
>
> **`不在已知失败基线里` 是 `fast` / `heavy` 套件失败的常态，不是异常。**
> 它不是「棘轮坏了」，而是「这支套件本来就不在棘轮语义内」（§2.1 的 job 归属规则）。
> 只有 `probes` job 的 3 支经济探针可以登记进 `known_probe_failures.json`。

### 4.3 `assertion-gate` job 红

| 现象 | 原因 | 处置 |
|---|---|---|
| `Missing assertion counts from upstream jobs` | 上游 job 失败/被取消，未发布 `outputs.assertions` | 先修上游 job，本门禁不接受「上游没跑」 |
| `Total assertions N below perf-baseline.json budget 16000` | 三 job 断言总和不足 | 查是哪个 job 计数掉了（`>>> fast/heavy/probes job counted assertions:` 日志行）。**不得靠下调 16000 放行**——`check_ci_suite_parity.py` 会拦：预算必须 ≥ `floor(17211 × 0.9) = 15489`，改到 15489 以下 `guards` job 直接红 |

### 4.4 本地 `run_all_tests.ps1` 与 CI 的结果不一致

| 现象 | 原因 | 处置 |
|---|---|---|
| 本地 `[FAIL] check_xxx.py` 且**一套 Godot 套件都没跑** | 守卫前置硬短路（`run_all_tests.ps1:255-256` 的 `--import` 在全部守卫之后） | 先修守卫；此时「断言全绿」是空的 |
| 本地全绿、CI 红（或反之） | 判定已收敛到 `tools/ci_suite_verdict.py`，两侧共用；差异只可能来自环境（隔离 APPDATA vs CI 的干净环境） | 比对 `VERDICT_REASON`；断言数差异属正常（`mobile_panels_test` 9449 vs 9477） |

---

## 5. 已知债务登记（棘轮，不是白名单）

基线文件：`godot_v2/core/_arch/known_probe_failures.json`。
判定实现：`tools/check_probe_ratchet.py`。

### 5.1 机制

- 基线内**已登记**的失败 ⇒ 放行 + 打 `::warning::`，但**计入断言总数**。
- 失败条数 **超过** 基线，或出现**基线外的新失败文本** ⇒ 阻断。
- 不在基线里的探针，任何失败都必须阻断（`check_probe_ratchet.py:100-110`）。
- 匹配规则：`known_failures` 存**稳定前缀**（不含随运行变化的数值），判定用子串包含匹配。
- 键名 = 脚本文件名去扩展名。CI 侧用 `basename ${suite} .gd`（ci.yml:309），
  本地侧用 `[System.IO.Path]::GetFileNameWithoutExtension($s.Script)`
  （`run_all_tests.ps1:314`）——**两侧都按脚本名对齐**，不依赖 `$suites` 里的显示 `Name`。

**这是棘轮不是白名单**：白名单是「这些失败永远不管」；棘轮是「这些失败已被看见并登记，
新增的一律拦下」。区别在 `midgame_density_probe`——它当前全绿（基线 0 项），
一旦新增失败同样会报红。

### 5.2 当前登记的债务（4 项）

| 探针 | 基线条数 | 失败内容 | 含义 |
|---|---|---|---|
| `dominance_probe` | 2 | `M11 agency_sref net worth gain <= +15%`<br>`M11 agency_stuff net worth gain <= +15%` | 「纯铺满代理、不扩门店/展厅」的终局净资产增益 +16~17.6%，超 +15% 上限 ⇒ 代理铺货是条未收口的套利路径 |
| `route_divergence_probe` | 2 | `Seed 26501: terminal net worth max/min >= 1.35`<br>`Seed 26502: terminal net worth max/min >= 1.35` | 同种子三流派终局分化仅 1.23~1.26x，低于 1.35x ⇒ 三条路线的玩法差异不足以让玩家感知选择有意义 |
| `midgame_density_probe` | 0 | — | 全绿，作为棘轮机制的对照 |

**登记原因 —— 这两条等的是一次产品决策，不是等一次重构**：

本轮硬约束是**禁止改玩家可见数值**，而修这两条**必然**要改经济参数，超出授权范围。
因此它们被登记为已知债务，而不是「技术债没修完」。下一位读者请注意区分这两者：

| 探针 | 现状 | 真正缺的是什么 |
|---|---|---|
| `dominance_probe` M11 | 纯铺满代理终局增益 **+16~17.6% > +15%** ⇒ 代理铺货是未收口的套利路径 | **产品侧决策**：代理铺货要不要收口、按什么强度收口。收口即改经济参数 |
| `route_divergence_probe` | 同种子三流派终局分化 **1.23~1.26x < 1.35x** ⇒ 路线差异不足以让玩家感知选择有意义 | **产品侧决策**：三条路线要不要拉开差距、拉开到多少。拉开即改经济参数 |

⇒ 两条都**不是**「代码写错了」，而是**玩法设计尚未拍板**。在产品决策落地之前，
任何「顺手把 0.06 改成 0.08」式的修复都会被 `check_numeric_drift.py` 拦下
（本轮唯一能防住数值偷改的护栏），所以登记为债务是唯一诚实的选项。
决策落地后按 §5.3「修好之后」移除基线条目。

### 5.3 什么时候该修、什么时候才允许再登记

**必须修代码（不得登记）**：
- 崩溃类失败（超时/缺哨兵/脚本错误/对象泄漏）——棘轮无权放行。
- 任何**新增**的断言失败。
- 非探针套件（`fast` / `heavy` 里的 22 套）的任何失败——它们不在棘轮语义内。

**修好之后**：
- 从 `known_probe_failures.json` 移除对应条目，并同步下调 `failed_count`。
- `--self-check` 会校验 `failed_count == len(known_failures)`，两者不一致即红。

**只有同时满足下列条件才允许新增登记**：
1. 失败指向**真实且已定位**的问题（不是「测试写错了」）；
2. 修复需要改玩家可见数值，**超出当前批次授权范围**；
3. 在基线的 `_analysis` 字段写清根因与影响；
4. 登记后 `--self-check` 通过，且 `run_all_tests.ps1` 与 CI 都能看到 `::warning::`；
5. **写清「等的是什么」**：是等一次产品决策，还是等一次重构/修 bug。
   两者对下一位读者的含义完全不同——只写「已知失败」会让人以为是技术债没修完。

### 5.4 关于 `mobile_panels_test` 的泄漏（历史 blocker，已解除）

根因在**测试侧 teardown 时序**：`queue_free()` 之后只等 1 帧不足以 flush 删除队列，
Godot 退出时仍有未释放实例。产品代码无泄漏。修法：`tests/mobile_panels_test.gd` 的
`await process_frame` 改为 `await _settle()`（复用该文件既有的「等 8 帧」抽象）。
修后实测 `passed=9477 failed=0` 且零泄漏。

⇒ 泄漏检查（`tools/ci_suite_verdict.py:107-108` 的 `has_leak` 分支）**保留**，
它是防回归的长期守卫；将来再次出现泄漏仍应判红，不得被白名单掉。
说明见 ci.yml:169-176。

---

## 6. 本地 pre-commit

`.githooks/pre-commit` 跑 7 项静态门禁（`set -e`，任一失败即阻断提交）：

```
python tools/validate_release_presets.py
python tools/check_ui_tokens.py
python tools/validate_data.py
python tools/check_inheritance_inversion.py godot_v2
python tools/check_core_architecture.py godot_v2
python tools/check_ci_suite_parity.py
python tools/update_source_manifest.py --check
```

**安装方式**：`git config core.hooksPath .githooks`（无需拷贝到 `.git/hooks/`）。
`tools/install_git_hooks.ps1` 即执行这一条。本仓库当前已配置
（`git config core.hooksPath` → `.githooks`），安装步骤见 `docs/RELEASE_CHECKLIST.md` §2 第 1 条
（第 17 行）。

pre-commit 与 CI guards 的差异：pre-commit 多了 `validate_release_presets.py`，
少了 `check_numeric_drift.py` / `check_facade_purity.py` / `check_preload_policy.py` /
`gen_baseline_values.py --check` / `check_probe_ratchet.py --self-check`。
这些差异不影响合并门禁——CI 的 `guards` job 才是权威判定。

---

## 7. 一次性验证夹具的处置

验证 CI 结构时用过的临时夹具（本地模拟 CI 的假 `godot`、补丁脚本、日志）**必须留在
`.tmp/` 下**。`.gitignore` 现在有两道防线：

```
.tmp/        # 目录（原有）
.tmp_*       # 根目录散落形式（新增）
```

新增 `.tmp_*` 的原因：历史上夹具散落在仓库根目录成 `.tmp_*` 形式，而 `.gitignore` 只忽略
`.tmp/` **目录**，导致 `git add -A` 会把「伪造测试结果」的脚本提交进仓库。
