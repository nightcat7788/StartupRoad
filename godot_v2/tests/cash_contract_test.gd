extends SceneTree
# 现金写入收口契约（B3）套件。
#
# 覆盖：apply_cash 正/负/零 delta 与返回余额、合法桶记账（含符号口径）、
#       bucket="" + 已登记/未登记 reason、非法桶名、3 个 ma_* 动态桶放行、
#       allow_negative、reserve/commit/rollback、defer/commit/discard、
#       set_cash_initial 不记账、cash_txn 不入存档、跨月令牌失效、
#       LedgerBuckets 的 20 桶 / 17 声明键 / 白名单元数据隔离。
#
# ★ 负例（拒绝变更）全部走 push_warning，**不用 push_error / assert**：
#   push_error 产出的 `ERROR:` 行会被 tools/ci_suite_verdict.py 的 ERROR_RE 命中，
#   使「设计内的正常拒绝」被判成崩溃类失败（实测验证）。故本套件输出里
#   只允许出现 WARNING: 行，且必须能被 ci_suite_verdict 判 PASS。
#
# ── mutation 自检记录（还原一律用 cp，禁用 git checkout --）──────────────────
#   1. cp tests/cash_contract_test.gd /tmp/cct.gd.bak
#   2. 把 t_apply_cost_bucket_polarity 里 `== 500` 改成 `== -500`（符号口径断言）
#   3. 跑本套件 ⇒ 必须 failed>=1 且打印 [FAIL]（证明断言真的在守东西）
#   4. cp /tmp/cct.gd.bak tests/cash_contract_test.gd 还原
#   实测：改坏后 failed=1，退出码 1；还原后 failed=0。
#   另一条已验证的变异：把 game_state.gd 契约体外的 add_reputation 附近注入
#   `cash += 1` ⇒ tools/check_core_architecture.py 仍报红（豁免未被扩大）。

var _passed: int = 0
var _failed: int = 0
var _failures: Array = []


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		_failures.append(label)
		printerr("[FAIL] " + label)


func _fresh(cash_value: int = 100000) -> GameState:
	var st := GameState.new()
	st.cash = cash_value
	st.month_ledger = GameState.new_month_ledger()
	return st


func _ledger_total(st: GameState) -> int:
	var total: int = 0
	for k in st.month_ledger.keys():
		total += absi(int(st.month_ledger[k]))
	return total


# ── LedgerBuckets 注册表 ────────────────────────────────────────────────────
func t_bucket_registry() -> void:
	_assert(LedgerBuckets.BUCKETS.size() == 20, "合法桶集合为 20 个（17 注册键 + 3 个 ma_* 动态桶）")
	_assert(LedgerBuckets.declared_count() == 17, "new_month_ledger() 声明键数恒为 17")
	_assert(LedgerBuckets.all().size() == 20, "all() 返回 20 个")
	for b in LedgerBuckets.BUCKETS:
		_assert(LedgerBuckets.is_valid(b), "注册表内的桶名 %s 必须通过校验" % b)
	_assert(not LedgerBuckets.is_valid("__not_a_bucket__"), "未登记的桶名必须被拒")
	_assert(not LedgerBuckets.is_valid(""), "空串不是合法桶名（它是「不记账」信号）")
	# 3 个 ma_* 动态桶必须放行 —— 它们不在 new_month_ledger() 的 17 键内，
	# 若白名单只按 17 键建，ma_* 进 apply_cash 会立刻被拒，而有 5 个测试断言在盯。
	for b in LedgerBuckets.DYNAMIC_BUCKETS:
		_assert(LedgerBuckets.is_valid(b), "动态桶 %s 必须放行" % b)
		_assert(LedgerBuckets.is_dynamic(b), "%s 必须被识别为动态桶" % b)
	_assert(not LedgerBuckets.is_dynamic("sales_revenue"), "sales_revenue 不是动态桶")
	# new_month_ledger() 的返回值刻意保持 17 键（存档结构不变）
	_assert(GameState.new_month_ledger().size() == 17, "new_month_ledger() 仍返回 17 键")


# ── 白名单：只认非下划线键 ──────────────────────────────────────────────────
func t_exception_whitelist() -> void:
	var reasons: Array[String] = GameState._cash_exception_reasons()
	_assert(reasons.size() == 6, "白名单恰好 6 条 reason（3 条 _ 开头元数据必须被排除）")
	_assert("monthly_fixed_cost_aggregate" in reasons, "已登记 reason 必须在集合内")
	_assert(not ("_rule" in reasons), "元数据 _rule 不得被当成合法 reason")
	_assert(not ("_rule_note" in reasons), "元数据 _rule_note 不得被当成合法 reason")
	_assert(not ("_line_numbers_note" in reasons), "元数据 _line_numbers_note 不得被当成合法 reason")


# ── apply_cash：delta 语义与返回余额 ────────────────────────────────────────
func t_apply_delta_and_return() -> void:
	var st := _fresh(100000)
	_assert(st.apply_cash(5000, "sales_revenue") == 105000, "delta>0 ⇒ 返回变更后余额")
	_assert(st.cash == 105000, "delta>0 ⇒ 现金增加")
	_assert(st.apply_cash(-3000, "operating_expense") == 102000, "delta<0 ⇒ 返回变更后余额")
	_assert(st.cash == 102000, "delta<0 ⇒ 现金减少")
	_assert(st.apply_cash(0, "sales_revenue") == 102000, "delta==0 ⇒ 余额不变")
	_assert(st.cash == 102000, "delta==0 ⇒ 现金不变")
	_assert(int(st.month_ledger.get("sales_revenue", 0)) == 5000, "delta==0 不进桶")


# ── apply_cash：记账符号口径（成本桶记正的数量级）───────────────────────────
func t_apply_cost_bucket_polarity() -> void:
	var st := _fresh(100000)
	st.apply_cash(-500, "operating_expense")
	_assert(int(st.month_ledger.get("operating_expense", 0)) == 500, "成本桶记正的数量级（cash -= X ⇒ 桶 +X）")
	st.apply_cash(700, "sales_revenue")
	_assert(int(st.month_ledger.get("sales_revenue", 0)) == 700, "收入桶记 +delta")
	st.apply_cash(-300, "non_operating")
	_assert(int(st.month_ledger.get("non_operating", 0)) == -300, "non_operating 记带符号 delta")
	st.apply_cash(200, "non_operating")
	_assert(int(st.month_ledger.get("non_operating", 0)) == -100, "non_operating 可正可负（净额）")
	# 动态桶同样走符号口径
	var st2 := _fresh(100000)
	st2.apply_cash(-800, "ma_integration_cost")
	_assert(int(st2.month_ledger.get("ma_integration_cost", 0)) == 800, "ma_integration_cost 记正的数量级")
	st2.apply_cash(900, "ma_operating_income")
	_assert(int(st2.month_ledger.get("ma_operating_income", 0)) == 900, "ma_operating_income 记 +delta")


# ── apply_cash：bucket="" + 已登记 reason ⇒ 改现金不记账 ────────────────────
func t_apply_no_bucket_registered_reason() -> void:
	var st := _fresh(100000)
	var before: int = _ledger_total(st)
	_assert(st.apply_cash(-1234, "", {"reason": "monthly_fixed_cost_aggregate"}) == 98766, "已登记 reason ⇒ 现金变更")
	_assert(st.cash == 98766, "已登记 reason ⇒ 现金确实变了")
	_assert(_ledger_total(st) == before, "已登记 reason ⇒ 不进任何桶")
	_assert(st.month_ledger.size() == 17, "账桶键数不变（未被动态追加）")


# ── apply_cash：拒绝路径（现金不变、不记账）─────────────────────────────────
func t_apply_rejections() -> void:
	var st := _fresh(100000)
	var before: int = _ledger_total(st)
	# 未登记 reason
	_assert(st.apply_cash(-500, "", {"reason": "__unregistered__"}) == 100000, "未登记 reason ⇒ 拒绝变更，现金不变")
	_assert(st.cash == 100000, "未登记 reason ⇒ 现金不变")
	# bucket="" 且完全没给 reason
	_assert(st.apply_cash(-500, "") == 100000, "bucket 为空且无 reason ⇒ 拒绝变更")
	_assert(st.cash == 100000, "bucket 为空且无 reason ⇒ 现金不变")
	# 元数据键被当成 reason 也必须拒绝（否则白名单形同虚设）
	_assert(st.apply_cash(-500, "", {"reason": "_rule"}) == 100000, "元数据键 _rule 不得放行")
	_assert(st.apply_cash(-500, "", {"reason": "_line_numbers_note"}) == 100000, "元数据键不得放行")
	# 非法桶名
	_assert(st.apply_cash(-500, "__not_a_bucket__") == 100000, "非法桶名 ⇒ 拒绝变更，现金不变")
	_assert(st.cash == 100000, "非法桶名 ⇒ 现金不变")
	_assert(_ledger_total(st) == before, "全部拒绝路径 ⇒ 不进任何桶")
	_assert(st.month_ledger.size() == 17, "拒绝路径不得动态追加账桶键")


# ── apply_cash：allow_negative ──────────────────────────────────────────────
func t_apply_allow_negative() -> void:
	var st := _fresh(1000)
	_assert(st.apply_cash(-5000, "operating_expense") == -4000, "allow_negative 默认 true ⇒ 允许透支")
	var st2 := _fresh(1000)
	_assert(st2.apply_cash(-5000, "operating_expense", {"allow_negative": false}) == 1000, "allow_negative=false ⇒ 拒绝变更")
	_assert(st2.cash == 1000, "allow_negative=false ⇒ 现金不变")
	_assert(int(st2.month_ledger.get("operating_expense", 0)) == 0, "allow_negative=false ⇒ 不记账")
	_assert(st2.apply_cash(-1000, "operating_expense", {"allow_negative": false}) == 0, "恰好扣到 0 不算透支")
	_assert(st2.cash == 0, "allow_negative=false 允许扣到 0")


# ── apply_cash：opts.defer ──────────────────────────────────────────────────
func t_apply_defer_opt() -> void:
	var st := _fresh(100000)
	_assert(st.apply_cash(-700, "operating_expense", {"defer": true}) == 99300, "defer=true ⇒ 现金立即变动")
	_assert(int(st.month_ledger.get("operating_expense", 0)) == 0, "defer=true ⇒ 账桶延迟，不立即记账")


# ── reserve / commit / rollback ─────────────────────────────────────────────
func t_reserve_rollback() -> void:
	var st := _fresh(100000)
	var before: int = _ledger_total(st)
	var tok: int = st.reserve_cash(5000, "financing_in", {"reason": "era_bridge_loan_advance"})
	_assert(tok > 0, "reserve_cash 返回令牌 > 0")
	_assert(st.cash == 105000, "reserve_cash(delta>0) ⇒ 现金增加（预留入账方向）")
	_assert(_ledger_total(st) == before, "预留阶段不记账")
	_assert(st.rollback_cash_reserve(tok), "rollback 成功")
	_assert(st.cash == 100000, "rollback ⇒ 现金回到原值")
	_assert(_ledger_total(st) == before, "rollback ⇒ 不记账")
	_assert(not st.rollback_cash_reserve(tok), "同一令牌不可重复回滚")
	_assert(st.cash == 100000, "重复回滚不改变现金")


func t_reserve_commit() -> void:
	var st := _fresh(100000)
	var tok: int = st.reserve_cash(-4000, "investing_out")
	_assert(tok > 0, "reserve_cash(delta<0) 返回令牌 > 0")
	_assert(st.cash == 96000, "reserve_cash(delta<0) ⇒ 现金减少（预留支出方向）")
	_assert(int(st.month_ledger.get("investing_out", 0)) == 0, "预留阶段不记账")
	_assert(st.commit_cash_reserve(tok), "commit 成功")
	_assert(int(st.month_ledger.get("investing_out", 0)) == 4000, "commit ⇒ 按令牌桶记账（成本桶记正的数量级）")
	_assert(st.cash == 96000, "commit 不再动现金")
	_assert(not st.commit_cash_reserve(tok), "同一令牌不可重复提交")


func t_reserve_failures() -> void:
	var st := _fresh(100000)
	_assert(st.reserve_cash(0, "financing_in") == 0, "delta==0 ⇒ 返回 0（预留失败）")
	_assert(st.cash == 100000, "delta==0 ⇒ 现金不变")
	_assert(st.reserve_cash(1000, "__not_a_bucket__") == 0, "非法桶名 ⇒ 返回 0")
	_assert(st.cash == 100000, "非法桶名 ⇒ 现金不变")
	_assert(st.reserve_cash(1000, "", {"reason": "__unregistered__"}) == 0, "未登记 reason ⇒ 返回 0")
	_assert(st.cash == 100000, "未登记 reason ⇒ 现金不变")
	_assert(not st.commit_cash_reserve(999999), "不存在的令牌 ⇒ commit 返回 false")
	_assert(not st.rollback_cash_reserve(999999), "不存在的令牌 ⇒ rollback 返回 false")
	_assert(st.cash == 100000, "无效令牌不改变现金")
	_assert(st.cash_txn.is_empty(), "失败预留不留下令牌")


# ── defer / commit_deferred / discard ───────────────────────────────────────
func t_defer_commit() -> void:
	var st := _fresh(100000)
	var pid: int = st.defer_cash(-2500)
	_assert(pid > 0, "defer_cash 返回 pending_id > 0")
	_assert(st.cash == 97500, "defer_cash ⇒ 现金立即变动")
	_assert(_ledger_total(st) == 0, "defer_cash ⇒ 尚未记账")
	_assert(st.commit_deferred_cash(pid, "operating_expense"), "commit_deferred_cash 成功")
	_assert(int(st.month_ledger.get("operating_expense", 0)) == 2500, "commit_deferred_cash ⇒ 按指定桶记账")
	_assert(st.cash == 97500, "commit_deferred_cash 不再动现金")
	_assert(not st.commit_deferred_cash(pid, "operating_expense"), "同一 pending_id 不可重复提交")


func t_defer_discard() -> void:
	var st := _fresh(100000)
	var pid: int = st.defer_cash(3000)
	_assert(pid > 0, "defer_cash 返回 pending_id > 0")
	_assert(st.cash == 103000, "defer_cash ⇒ 现金立即变动")
	_assert(st.discard_deferred_cash(pid), "discard 成功")
	_assert(st.cash == 103000, "discard ⇒ 现金不回滚")
	_assert(_ledger_total(st) == 0, "discard ⇒ 不进任何桶")
	_assert(not st.discard_deferred_cash(pid), "同一 pending_id 不可重复丢弃")


func t_defer_failures() -> void:
	var st := _fresh(100000)
	_assert(st.defer_cash(0) == 0, "delta==0 ⇒ 返回 0")
	_assert(st.cash == 100000, "delta==0 ⇒ 现金不变")
	var pid: int = st.defer_cash(-1000)
	_assert(not st.commit_deferred_cash(pid, "__not_a_bucket__"), "非法桶名 ⇒ commit_deferred_cash 返回 false")
	_assert(_ledger_total(st) == 0, "非法桶名 ⇒ 不记账")
	_assert(st.cash == 99000, "非法桶名 ⇒ 现金不回滚（令牌仍有效）")
	_assert(st.commit_deferred_cash(pid, "operating_expense"), "改用合法桶后仍可提交")
	_assert(int(st.month_ledger.get("operating_expense", 0)) == 1000, "合法桶记账成功")
	_assert(not st.commit_deferred_cash(pid, "sales_revenue"), "已提交令牌不可再用")


# ── set_cash_initial ────────────────────────────────────────────────────────
func t_set_cash_initial() -> void:
	var st := _fresh(100000)
	st.set_cash_initial(777)
	_assert(st.cash == 777, "set_cash_initial 置值")
	_assert(_ledger_total(st) == 0, "set_cash_initial 不进任何桶")
	_assert(st.month_ledger.size() == 17, "set_cash_initial 不追加账桶键")
	st.set_cash_initial(-5000)
	_assert(st.cash == -5000, "set_cash_initial 不受 allow_negative 约束（初始化不是变更）")


# ── 存档往返：cash_txn 不入存档 ─────────────────────────────────────────────
func t_txn_not_serialized() -> void:
	var st := _fresh(100000)
	var tok: int = st.reserve_cash(1000, "financing_in")
	var pid: int = st.defer_cash(500)
	_assert(not st.cash_txn.is_empty(), "前置：令牌表非空")
	var d: Dictionary = st.to_dict()
	_assert(not d.has("cash_txn"), "to_dict() 不写 cash_txn")
	_assert(not d.has("cash_txn_seq"), "to_dict() 不写 cash_txn_seq")
	var st2: GameState = GameState.from_dict(JSON.parse_string(JSON.stringify(d)))
	_assert(st2.cash_txn.is_empty(), "from_dict() 后令牌表为空（事务不跨存档复活）")
	_assert(st2.cash_txn_seq == 0, "from_dict() 后序号归零")
	_assert(not st2.commit_cash_reserve(tok), "读档后旧令牌不可提交")
	_assert(not st2.commit_deferred_cash(pid, "sales_revenue"), "读档后旧 pending_id 不可提交")
	_assert(st2.cash == 101500, "读档后现金为序列化时的值")
	# 存档键集不得因 B3 扩大
	_assert(d.size() == 241, "to_dict() 键数仍为 241（存档格式零变更）")


# ── 跨月：令牌失效 ──────────────────────────────────────────────────────────
func t_tokens_expire_at_month_end() -> void:
	var st := _fresh(100000)
	var tok: int = st.reserve_cash(1000, "financing_in")
	var pid: int = st.defer_cash(500)
	_assert(not st.cash_txn.is_empty(), "前置：令牌表非空")
	st.reset_month_ledger()
	_assert(st.cash_txn.is_empty(), "reset_month_ledger 清空令牌表")
	_assert(not st.commit_cash_reserve(tok), "跨月后 reserve 令牌不可提交")
	_assert(not st.rollback_cash_reserve(tok), "跨月后 reserve 令牌不可回滚")
	_assert(not st.commit_deferred_cash(pid, "sales_revenue"), "跨月后 pending_id 不可提交")
	_assert(not st.discard_deferred_cash(pid), "跨月后 pending_id 不可丢弃")
	_assert(st.cash == 101500, "令牌失效不改变现金（已发生的现金变动不回滚）")
	_assert(_ledger_total(st) == 0, "令牌失效 ⇒ 不产生任何记账")
	# 序号继续自增，不回退（避免跨月令牌号复用）
	var tok2: int = st.reserve_cash(100, "financing_in")
	_assert(tok2 > tok, "令牌序号单调递增，不复用已失效的号")


# ── 平行桶：同一笔钱进两个桶必须两次调用，严禁去重 ────────────────────────
func t_parallel_buckets_not_deduped() -> void:
	var st := _fresh(100000)
	var rev: int = 4000
	# 模拟 market_sim.gd:3306/3310 —— 同一笔 rev 进两个用途不同的桶
	st.apply_cash(rev, "own_sw_order_rev")
	st.record_ledger("sales_revenue", rev)
	_assert(int(st.month_ledger.get("own_sw_order_rev", 0)) == rev, "平行桶①：订单来源拆分")
	_assert(int(st.month_ledger.get("sales_revenue", 0)) == rev, "平行桶②：损益推导")
	_assert(st.cash == 104000, "同一笔钱只动一次现金（第二次只记账）")
	# 条件桶名：运行时只进一个桶
	var st2 := _fresh(100000)
	var bucket: String = "own_hw_order_rev" if true else "own_sw_order_rev"
	st2.apply_cash(rev, bucket)
	_assert(int(st2.month_ledger.get("own_hw_order_rev", 0)) == rev, "条件桶名 ⇒ 命中分支记账")
	_assert(int(st2.month_ledger.get("own_sw_order_rev", 0)) == 0, "条件桶名 ⇒ 另一分支不进桶")


func _init() -> void:
	t_bucket_registry()
	t_exception_whitelist()
	t_apply_delta_and_return()
	t_apply_cost_bucket_polarity()
	t_apply_no_bucket_registered_reason()
	t_apply_rejections()
	t_apply_allow_negative()
	t_apply_defer_opt()
	t_reserve_rollback()
	t_reserve_commit()
	t_reserve_failures()
	t_defer_commit()
	t_defer_discard()
	t_defer_failures()
	t_set_cash_initial()
	t_txn_not_serialized()
	t_tokens_expire_at_month_end()
	t_parallel_buckets_not_deduped()
	for f in _failures:
		print("CASH_CONTRACT_STILL_FAILING: %s" % String(f))
	print("CASH_CONTRACT_RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)
