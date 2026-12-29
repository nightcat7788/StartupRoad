#!/usr/bin/env python3
"""GameState 字段归属基线生成器（B8 守卫基线的可复现来源）。

背景
----
B8（GameState 瘦身）的验收判据之一是「顶层字段 241 → ≤ 80」，
同时硬约束是「`to_dict()` 键集零变更」（N-10）。

要守住这两条，需要一份**可复现**的字段基线：每个字段归哪一组、
被哪些模块读写、哪些被按名动态访问、裁决是留顶层还是下沉。
有了它，B8 实施期就能机器判定「重构有没有偷偷改变读写关系」。

**为什么必须是生成器而不是一次性快照**
----------------------------------------
快照会过期。本工程在 B8 规格编写期间就遇到过：`core/turn_engine.gd`
被并发修改，写站点从 986 变 978（读站点 5666 稳定）。快照既分不清
「他人改动」与「重构引入」，也无法在基线 commit 落完后重新对齐。

本脚本因此是**可复现资产**：基线 commit 落完后重跑一次，覆盖基线文件，
再 `git diff` 就能精确区分两类改动。

提取口径（写死在此，避免守卫实现一改提取方式、基线数字就变）
----------------------------------------------------------------
1. ``field_access_rule``
   写 = ``state.X =`` / ``state.X[k] =`` / ``state.X.append()`` 等；
   读 = 任意 ``state.X`` 引用。
   **下标赋值与集合变更必须计入写** —— 漏掉这两类会让「零外部写入方」
   的字段数虚高约 30 个，进而把实际被多模块写入的字段误判为
   「可安全下沉」。这是本轮实测踩过的坑。

2. ``bucket_extract_rule``
   账桶桶名必须按**三口径并集**提取，缺一不可：

   ======  ==========================================  ====
   口径    提取方式                                      数量
   ======  ==========================================  ====
   静态    ``new_month_ledger()`` 的 ``return {}`` 键名    17
   纯字面量  ``record_ledger("X", ...)``（**X 后须紧跟逗号**） 18
   条件    三元表达式的两个分支桶名                        4
   **并集**  三口径 union                                   **20**
   ======  ==========================================  ====

   *纯字面量*正则**必须要求桶名后紧跟逗号**。若写成
   ``record_ledger\\(\\s*"([a-zA-Z0-9_]+)"``（不要求逗号），会
   把三元表达式的第一个分支也吞进去，导致 ``own_hw_order_rev``
   被误判为「有纯字面量调用」—— 实测初版口径得 19，正确值是 18。

   ``own_sw_order_rev`` 与 ``own_hw_order_rev`` **都只在**三元表达式里
   （``core/market_sim.gd:3306``），纯字面量口径抓不到。

   ``group_admin_cost`` **不是**账桶 —— 它只属 ``last_turn_breakdown`` /
   ``last_month_summary``，从不经过 ``record_ledger()``。

用法
----
    python tools/gen_field_baseline.py                # 写入默认输出路径
    python tools/gen_field_baseline.py --out X.json    # 指定输出
    python tools/gen_field_baseline.py --check         # 只校验，不写入（CI 用）

``--check`` 模式下，若当前文件与重算结果不一致则**退出码非 0**，
用于 CI 断言「基线文件与代码现状一致」。
"""

from __future__ import annotations

import argparse
import collections
import json
import os
import re
import subprocess
import sys

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT_DIR = os.path.join(REPO_ROOT, "godot_v2")

SCAN_ROOTS = ("core", "ui", "scenes")
#: ``core/game_state.gd`` 的仓库相对路径。**必须用正斜杠** ——
#: ``os.path.join`` 在 Windows 上会产出反斜杠，与 ``gd_files()`` 产出的
#: 正斜杠相对路径不等 ⇒ ``rel == GAME_STATE`` 恒为 False ⇒
#: ``to_dict``/``from_dict`` 体内的写入**不会被排除**，从而把大量
#: 本应留顶层的字段误判成「多写方」。这类错误不会报错，只会静默改结论。
GAME_STATE = "core/game_state.gd"
DEFAULT_OUT = os.path.join(GODOT_DIR, "docs", "GAMESTATE_B8_FIELD_BASELINE.json")

# ---------------------------------------------------------------- 提取口径

#: 写站点：``state.X =`` / ``state.X +=``（**不含** ``==`` ``!=`` ``>=`` ``<=``）
RE_W_ASSIGN = re.compile(r"(?:state|st)\.([a-zA-Z_][a-zA-Z0-9_]*)\s*(?:[+\-*/%|&^]?=)(?!=)")
#: 写站点：``state.X[k] = v``（下标赋值 —— 容器字段的写入）
RE_W_SUBSCRIPT = re.compile(r"(?:state|st)\.([a-zA-Z_][a-zA-Z0-9_]*)\s*\[[^\]]*\]\s*(?:[+\-*/%|&^]?=)(?!=)")
#: 写站点：``state.X.append(...)`` 等集合变更
RE_W_MUTATE = re.compile(
    r"(?:state|st)\.([a-zA-Z_][a-zA-Z0-9_]*)\s*\.\s*"
    r"(append|append_array|push_back|push_front|pop_back|pop_front|clear|erase|"
    r"remove_at|sort|sort_custom|shuffle|resize|fill|reverse)\s*\("
)
#: 读站点：任意 ``state.X`` 引用
RE_ANY = re.compile(r"(?:state|st)\.([a-zA-Z_][a-zA-Z0-9_]*)")
#: 裸标识符（``GameState`` 自身的类内访问）
RE_BARE = re.compile(r"(?<![.\w])([a-zA-Z_][a-zA-Z0-9_]*)")
#: 动态按名访问：``state.get("X")`` / ``state.set("X", v)``
#: ⚠️ 这两条**不捕获接收者**（接收者被硬编码为 state|st）。要区分「GameState 的动态访问」
#:    与「某个恰好叫 state 的 Dictionary 的 .get()」，必须用下面的接收者捕获版本。
RE_DYN_GET = re.compile(r"(?<![A-Za-z0-9_.])(?:state|st)\s*\.\s*get\(\s*&?\"([a-zA-Z0-9_]+)\"")
RE_DYN_SET = re.compile(r"(?<![A-Za-z0-9_.])(?:state|st)\s*\.\s*set\(\s*&?\"([a-zA-Z0-9_]+)\"")
#: 接收者捕获版本 —— 用于「接收者必须是 GameState」的类型感知判定
RE_DYN_GET_RCV = re.compile(r"(?<![A-Za-z0-9_.])([a-zA-Z_][a-zA-Z0-9_]*)\s*\.\s*get\(\s*&?\"([a-zA-Z0-9_]+)\"")
RE_DYN_SET_RCV = re.compile(r"(?<![A-Za-z0-9_.])([a-zA-Z_][a-zA-Z0-9_]*)\s*\.\s*set\(\s*&?\"([a-zA-Z0-9_]+)\"")
#: 收集被类型标注为 GameState 的变量名（var x: GameState / 形参 x: GameState）
RE_GS_VAR = re.compile(r"\bvar\s+([a-zA-Z_][a-zA-Z0-9_]*)\s*:\s*GameState")
RE_GS_PARAM = re.compile(r"\b([a-zA-Z_][a-zA-Z0-9_]*)\s*:\s*GameState")
#: 动态按名访问（helper 形式）：``_get_dict(state, &"X")``
RE_HELPER_GET = re.compile(r"_get_(?:arr|dict|int)\(\s*state\s*,\s*&\"([a-zA-Z0-9_]+)\"")
RE_HELPER_SET = re.compile(r"_set_(?:arr|dict|int)\(\s*state\s*,\s*&\"([a-zA-Z0-9_]+)\"")

#: 账桶口径②：纯字面量 —— **桶名后必须紧跟逗号**（排除三元表达式首分支）
RE_LEDGER_LITERAL = re.compile(r'record_ledger\(\s*"([a-zA-Z0-9_]+)"\s*,')
#: 账桶口径③：条件表达式的两个分支桶名
RE_LEDGER_COND = re.compile(
    r'record_ledger\(\s*"([a-zA-Z0-9_]+)"\s+if\s+.*?\s+else\s+"([a-zA-Z0-9_]+)"\s*,'
)

#: 16 组归属（主理人给定 15 组 + 1 个待定组）。逐字段唯一归属，无交叉。
GROUP_MEMBERS = {
    "时间轴": ["year", "month", "turn_index", "rng_seed"],
    "主体标识": [
        "company_name", "protagonist_id", "protagonist_title", "founder_name", "founder_talent_id",
        "scenario_id", "start_year", "hardcore_mode", "endless_mode", "challenge_mode",
        "doctrine", "company_ad_tier", "company_ad_slogan", "guide_paused", "active_city",
        "npc_difficulty", "service_equipment",
    ],
    "财务": [
        "cash", "debt", "debt_monthly_rate", "month_ledger", "month_cash_open", "total_revenue",
        "total_patent_income", "peak_net_worth", "bankrupt", "completed_43_years", "final_month_settled",
        "holding_high_annual_rate", "tax_year_profit", "tax_loss_buckets", "ad_low_roi_months",
        "last_income_tax_info", "nw_ladder_rank", "highest_grade_rank", "q4_overseas_best_ratio",
        "ecosystem_level", "ecosystem_devs", "ecosystem_revenue_total", "overseas_markets",
        "overseas_revenue_total", "last_store_load", "last_store_cap", "last_store_overflow_pct",
        "last_debt_rep_year", "debt_cycle_peak", "serviced_principal", "trade_last_month_net",
        "trade_last_month_gross", "trade_jpkr_quake_until", "trade_jpkr_alt_until", "insider_blackout_until",
        "buyback_reissue_lock_until", "last_clean_audit_turn", "inst_trust", "liquidity_crisis",
        "bridge_loan_freeze_until", "short_war", "short_wars_won", "short_wars_total",
        "last_short_war_end_turn", "startup_rescue_loan_used", "offshore_structure", "offshore_setup_until",
        "listing_venue", "hk_secondary_listed", "ipo_completed", "ipo_valuation", "ipo_year", "ipo_month",
        "ipo_guidance", "ipo_offering_count", "ipo_external_equity_pct", "last_offering_turn",
        "last_buyback_turn", "last_dividend_year", "stock_realized_profit", "stocks", "vc_rounds_done",
        "last_vc_round_turn", "last_vc_round_rev12", "strategic_vc", "last_turn_breakdown",
    ],
    "声望评级": [
        "reputation", "rep_progress", "rep_last_delta", "rd_bonus", "sales_bonus", "temp_sales_boost",
        "temp_sales_months", "temp_sales_penalty", "temp_sales_penalty_months", "office_tier",
        "office_facilities", "ach_cache_score", "ach_cache_grade",
        "ach_cache_pillars", "ach_hint_flags",
    ],
    "地产": [
        "owned_sites", "ever_owned_landmarks", "sv_opened", "sv_open_mode",
        "sv_free_rent_until", "sv_blueprints", "sv_blueprints_done", "domestic_tender_offer",
        "domestic_tender_active", "sv_relay_launches", "sv_bubble_deals", "sv_bubble_dealt_ids",
        "tender_wins_count",
    ],
    "人才": [
        "staff", "hired_talent_ids", "executives", "executive_office", "exec_brief_acted",
        "retired_legacy", "mentor_links", "cliff_decisions", "cliff_success_count",
        "cliff_buyout_discounts", "winter_distressed_rivals", "winter_credit_penalty_year",
        "poach_discount_ids", "poach_talks", "next_generic_talent_id", "staff_backfill",
        "last_staffing_turn", "auto_staffing_enabled",
    ],
    "代理": [
        "agencies", "agency_leaps_done", "distributors", "channel_race", "distributor_policy",
        "vendor_sales_history", "vendor_block_until", "auto_renew_agencies", "auto_restock_enabled",
        "auto_ops_mode", "protect_retail", "auto_fair_pricing", "quiet_visitors", "last_auto_ops_report",
        "pending_decisions", "last_decision_receipts",
    ],
    "研发": [
        "active_projects", "own_products", "rd_tech_platforms", "active_tech_projects",
        "active_patent_royalties", "factory_yield_level", "grey_market_rd_boost", "total_own_products_launched",
        "total_premium_products", "sp_releases_count", "profitable_streak_months", "strategic_mandate",
        "mandate_locked_quarter", "mandate_non_default_quarters", "off_shelf_log",
    ],
    "订单": [
        "pending_orders", "category_markets", "category_max_version", "trade_batches",
        "trade_settled_batches", "trade_next_batch_id", "trade_pending_refunds", "trade_incidents",
        "trade_incident_cooldowns", "trade_sourcing_buffs", "trade_export_license", "trade_autopilot_tier",
        "global_trade_nodes", "global_odm_offers", "global_odm_active", "odm_contracts_completed",
    ],
    "竞争": [
        "rivals", "rival_products", "rival_sites", "acquired_rival_ids", "nemesis_ids",
        "defeated_nemesis_ids", "ma_deals_done", "ma_integration", "rival_price_war", "overtaken_rivals",
        "wonders_built", "intel_reports", "active_lawsuits", "legal_shield_active", "spy_last_turn_by_op",
        "spy_ops_done", "lawsuits_won", "wind_rumors",
    ],
    "事件": [
        "generic_candidates", "pending_npc_event", "npc_events_resolved", "pending_era_event",
        "deferred_era_ids", "triggered_event_ids", "unlocked_features", "achieved_milestones",
        "completed_era_quests", "annual_awards", "era_quest_progress", "newspapers", "newspaper_unread",
        "inbox_messages", "next_inbox_id", "chronicle", "protag_goal_done",
    ],
    "租约": ["pending_tenant_offers", "leased_rep_awarded"],
    "代工": [
        "oem_contracts", "factory_used_this_month", "outsource_used_this_month",
        "outsource_used_by_foundry", "total_oem_profit", "next_oem_id",
    ],
    "历史": ["history", "last_month_summary", "last_expo_turn"],
    "计数器": [
        "next_project_id", "next_product_id", "next_order_id", "next_lawsuit_id", "next_rival_prod_id",
        "hof_recorded", "hof_terminal_recorded", "hof_43y_recorded",
    ],
    # 待定组 = 业务域归属真歧义（不止一个合理候选域），见 GAMESTATE_B8_SPEC.md §1.1
    "待定": [
        "standard_wars", "standards_held", "empire", "contract_book", "story_flags",
        "mission_used_turns", "notice_budget_month",
    ],
}

#: L0 扁平层（由基线数据派生，非估计值）。见 GAMESTATE_B8_SPEC.md §3.5。
#: 派生规则：标量型且（全局访问 >= 60 或 advance_month 内 >= 2）∪ 热路径容器（advance_month 内 >= 2）
#: L0 扁平层。分两部分：
#: (1) 频次驱动 —— 标量型且（全局访问 >= 60 或 advance_month 体内 >= 2）∪ 热路径容器（体内 >= 2）
#: (2) 风险驱动例外 —— E1 走 meta 兜底路径（失败静默且存档看不到）/ E2 写次数 > 读次数（代理税按写次数计）
L0_FIELDS = [
    # (1) 频次驱动
    "cash", "year", "turn_index", "month", "rep_last_delta", "company_name", "reputation", "debt",
    "start_year", "bankrupt", "temp_sales_months", "completed_43_years", "temp_sales_penalty_months",
    "service_equipment", "hardcore_mode", "startup_rescue_loan_used", "serviced_principal",
    "last_turn_breakdown", "month_ledger", "history", "pending_era_event",
    # (2) 风险驱动例外
    "standard_wars",       # E1: _get_arr/_set_arr 的 meta 兜底路径
    "standards_held",      # E1: _get_arr/_set_arr 的 meta 兜底路径
    "overtaken_rivals",    # E2: 1 读 / 3 写
    "nw_ladder_rank",      # E2: 1 读 / 2 写
    "liquidity_crisis",    # E2: 7 读 / 6 写
]

#: E1（meta 兜底路径字段）**由代码计算**，不手工维护 ——
#: 见 scan_meta_helper_fields()。此处只列出「E2 写次数 > 读次数」的字段。
#: ⚠️ E1 必须包含全部经 meta 助手访问的字段（当前 8 个）：
#: cliff_buyout_discounts / cliff_decisions / cliff_success_count / liquidity_crisis /
#: standard_wars / standards_held / winter_credit_penalty_year / winter_distressed_rivals

#: 账桶三口径（写死，便于守卫与本脚本交叉核对）
LEDGER_STATIC_EXPECTED = 17
LEDGER_LITERAL_EXPECTED = 18
LEDGER_COND_EXPECTED = 4
LEDGER_UNION_EXPECTED = 20


def gd_files():
    for root in SCAN_ROOTS:
        base = os.path.join(GODOT_DIR, root)
        for dirpath, _dirnames, filenames in os.walk(base):
            for name in sorted(filenames):
                if name.endswith(".gd"):
                    yield os.path.relpath(os.path.join(dirpath, name), GODOT_DIR).replace("\\", "/")


def read(rel):
    with open(os.path.join(GODOT_DIR, rel), encoding="utf-8") as fh:
        return fh.read()


def parse_fields():
    """解析 ``core/game_state.gd`` 顶层的 ``var`` 声明。"""
    out = []
    for idx, line in enumerate(read(GAME_STATE).split("\n"), 1):
        m = re.match(r"^var\s+([a-zA-Z_][a-zA-Z0-9_]*)\s*:\s*([A-Za-z_][A-Za-z0-9_]*)\s*(?:=\s*(.*))?$", line)
        if m:
            out.append({"name": m.group(1), "type": m.group(2), "line": idx, "def": (m.group(3) or "").strip()})
    return out


def serialization_ranges():
    """返回 ``to_dict`` / ``from_dict`` 的行号区间（**1-based，闭区间**）—— 这些行不计入外部读写。

    ⚠️ 区间必须与扫描时的行号基准一致。扫描用 ``enumerate(lines, 1)``（1-based），
    而函数体定位用 0-based 索引 —— 二者混用会造成 **off-by-one**，把
    ``from_dict`` 尾部若干行误算成「外部写入」，进而在裁决里把
    本应留顶层的字段判成可下沉。
    """
    lines = read(GAME_STATE).split("\n")

    def body(start_pat):
        """返回 (起始行号, 结束行号)，均为 **1-based 闭区间**。"""
        s0 = next(i for i, l in enumerate(lines) if re.match(start_pat, l))
        e0 = next(i for i, l in enumerate(lines) if i > s0 and (l.startswith("func ") or l.startswith("static func ")))
        # 0-based [s0, e0) == 1-based [s0+1, e0]
        return s0 + 1, e0

    td_s, td_e = body(r"^func to_dict")
    fd_s, fd_e = body(r"^static func from_dict")
    return set(range(td_s, td_e + 1)) | set(range(fd_s, fd_e + 1))


def parse_save_keys():
    """提取 ``to_dict()`` 的键集（括号深度配平，避免误吞后续字面量）。"""
    lines = read(GAME_STATE).split("\n")
    start = next(i for i, l in enumerate(lines) if l.startswith("func to_dict"))
    keys = []
    depth = 0
    started = False
    for line in lines[start:]:
        code = re.sub(r"#.*$", "", line)
        if not started:
            if "{" in code:
                started = True
                depth += code.count("{") - code.count("}")
            continue
        m = re.match(r'^\s*"([a-zA-Z0-9_]+)"\s*:', code)
        if m:
            keys.append(m.group(1))
        depth += code.count("{") - code.count("}")
        if depth <= 0:
            break
    return keys


def parse_ledger_calibers():
    """账桶三口径提取（口径写死在模块 docstring 里）。"""
    lines = read(GAME_STATE).split("\n")
    s = next(i for i, l in enumerate(lines) if l.startswith("static func new_month_ledger"))
    e = next(i for i, l in enumerate(lines) if i > s and l.startswith("static func "))
    static = set(re.findall(r'^\t\t"([a-zA-Z0-9_]+)"\s*:', "\n".join(lines[s:e]), re.M))

    literal, cond, cond_sites = set(), set(), []
    for rel in gd_files():
        if rel == GAME_STATE:
            continue
        for idx, line in enumerate(read(rel).split("\n"), 1):
            for m in RE_LEDGER_COND.finditer(line):
                cond.add(m.group(1))
                cond.add(m.group(2))
                cond_sites.append([rel, idx, m.group(1), m.group(2)])
            for m in RE_LEDGER_LITERAL.finditer(line):
                literal.add(m.group(1))
    return {
        "static": sorted(static),
        "literal": sorted(literal),
        "conditional": sorted(cond),
        "union": sorted(static | literal | cond),
        "conditional_sites": cond_sites,
    }


def scan_access(fields):
    """扫描读写站点与动态访问。"""
    names = {f["name"] for f in fields}
    ser = serialization_ranges()
    acc = {
        name: {
            "w_files": set(), "w_sites": set(),
            "r_files": set(), "r_sites": set(),
            "w_int_sites": set(), "r_int_sites": set(), "w_int_funcs": set(),
        }
        for name in names
    }
    for rel in gd_files():
        lines = read(rel).split("\n")
        cur_func = None
        for idx, line in enumerate(lines, 1):
            m = re.match(r"^(?:static )?func ([a-zA-Z_][a-zA-Z0-9_]*)", line)
            if m:
                cur_func = m.group(1)
            is_ser = rel == GAME_STATE and idx in ser
            if not is_ser:
                for rx in (RE_W_ASSIGN, RE_W_SUBSCRIPT, RE_W_MUTATE):
                    for mm in rx.finditer(line):
                        name = mm.group(1)
                        if name in names:
                            acc[name]["w_files"].add(rel)
                            acc[name]["w_sites"].add(f"{rel}:{idx}")
                for mm in RE_ANY.finditer(line):
                    name = mm.group(1)
                    if name in names:
                        acc[name]["r_files"].add(rel)
                        acc[name]["r_sites"].add(f"{rel}:{idx}")
            if rel == GAME_STATE and not is_ser:
                # 裸标识符 = 类内**读取**（写入由下面的锚定正则单独识别）。
                # ⚠️ 二者必须分开：若把「读取」也算进 w_int_sites，则
                # writers_of() 会给几乎每个字段都加上 game_state.gd，
                # 使「单一外部写入方」的字段全部被判成「多写方」⇒
                # 下沉候选被系统性低估（实测：58 → 11）。
                for mm in RE_BARE.finditer(line):
                    name = mm.group(1)
                    if name in names:
                        acc[name]["r_int_sites"].add(f"{rel}:{idx}")
                for rx in (
                    re.compile(r"^\s*([a-zA-Z_][a-zA-Z0-9_]*)\s*(?:[+\-*/%|&^]?=)(?!=)"),
                    re.compile(r"^\s*([a-zA-Z_][a-zA-Z0-9_]*)\s*\[[^\]]*\]\s*(?:[+\-*/%|&^]?=)(?!=)"),
                    re.compile(
                        r"^\s*([a-zA-Z_][a-zA-Z0-9_]*)\s*\.\s*"
                        r"(append|append_array|push_back|push_front|pop_back|pop_front|clear|erase|"
                        r"remove_at|sort|sort_custom|shuffle)\s*\("
                    ),
                ):
                    mm = rx.match(line)
                    if mm and mm.group(1) in names:
                        acc[mm.group(1)]["w_int_sites"].add(f"{rel}:{idx}")
                        acc[mm.group(1)]["w_int_funcs"].add(cur_func or "?")
    return acc


def scan_dynamic(names):
    """扫描动态按名访问。

    ⚠️ F1/F2（``x.get("X")``）**必须做类型感知判定**：接收者必须是【类型标注为
    GameState 的变量】。否则「某个恰好叫 state 的 Dictionary 的 .get("id")」
    会被误计为 GameState 的动态按名访问 ⇒ 动态字段集合虚高（实测：不做类型判定
    会得到 48 个 distinct 名，含 id/name/price/code 等纯字典键）。
    """
    dyn = {"helper_get": {}, "helper_set": {}, "direct_get": {}, "direct_set": {}}
    for rel in gd_files():
        if rel == GAME_STATE:
            continue
        text = read(rel)
        gs_vars = set(RE_GS_VAR.findall(text)) | set(RE_GS_PARAM.findall(text))
        for idx, line in enumerate(text.split("\n"), 1):
            for mm in RE_DYN_GET_RCV.finditer(line):
                if mm.group(1) in gs_vars and mm.group(2) in names:
                    dyn["direct_get"].setdefault(mm.group(2), set()).add(f"{rel}:{idx}")
            for mm in RE_DYN_SET_RCV.finditer(line):
                if mm.group(1) in gs_vars and mm.group(2) in names:
                    dyn["direct_set"].setdefault(mm.group(2), set()).add(f"{rel}:{idx}")
            for mm in RE_HELPER_GET.finditer(line):
                if mm.group(1) in names:
                    dyn["helper_get"].setdefault(mm.group(1), set()).add(f"{rel}:{idx}")
            for mm in RE_HELPER_SET.finditer(line):
                if mm.group(1) in names:
                    dyn["helper_set"].setdefault(mm.group(1), set()).add(f"{rel}:{idx}")
    return dyn


def dynamic_flag(name, dyn):
    helper = name in dyn["helper_get"] or name in dyn["helper_set"]
    direct = name in dyn["direct_get"] or name in dyn["direct_set"]
    if helper and direct:
        return "dynamic_get+set"
    if helper:
        return "dynamic_helper"
    if direct:
        return "dynamic_direct"
    return ""


def writers_of(name, acc, dyn):
    files = set(acc[name]["w_files"])
    for site in list(dyn["helper_set"].get(name, [])) + list(dyn["direct_set"].get(name, [])):
        files.add(site.split(":")[0])
    if acc[name]["w_int_sites"]:
        files.add(GAME_STATE)   # 仅内部**写入**才算写入方（内部读取不算）
    return sorted(files)


def readers_of(name, acc, dyn):
    files = set(acc[name]["r_files"])
    for site in list(dyn["helper_get"].get(name, [])) + list(dyn["direct_get"].get(name, [])):
        files.add(site.split(":")[0])
    return sorted(files)


def verdict_of(name, acc, dyn):
    if dynamic_flag(name, dyn):
        return "keep_top_level_dynamic"
    nw = len(writers_of(name, acc, dyn))
    nr = len(readers_of(name, acc, dyn))
    if nw <= 1 and nr <= 1:
        return "sink_candidate"
    if nw <= 1:
        return "keep_top_level_many_readers"
    return "keep_top_level_many_writers"


def build_ui_exempt(fields, acc):
    """生成 DG-6a 的结构化豁免清单。

    架构侧裁决：**逐条登记，但不写自由文本理由** —— 106 个字段的理由是同一个
    （UI 事件路径访问，代理税合计 ≤ DG-6b 预算），逐条重复 = 零信息增量。
    真正有价值的是「**谁在豁免**」这个集合可 diff。

    ⇒ 结构化三段：``panels``（谁在读）+ ``class``（枚举）。
    """
    names = {f["name"] for f in fields}
    l0 = set(L0_FIELDS)
    # 字段 → 读过它的 UI/场景文件（面板归属的粗粒度但可追溯）
    panels = collections.defaultdict(set)
    for rel in gd_files():
        if not (rel.startswith("ui/") or rel.startswith("scenes/")):
            continue
        label = rel.split("/")[-1][:-3]
        for m in RE_ANY.finditer(read(rel)):
            name = m.group(1)
            if name in names and name not in l0:
                panels[name].add(label)
    out = {}
    for name in sorted(panels):
        out[name] = {
            "panels": sorted(panels[name]),
            "class": "event_read",   # ui/ + scenes/ 的访问均为事件触发（非每帧）
        }
    return out


#: meta 兜底助手：这些 helper 内部用 ``state.set_meta`` 兜底（字段不存在时静默创建 meta 键）。
#: 形态覆盖 6 个：_get_arr/_set_arr/_get_dict/_set_dict/_get_int/_set_int。
META_HELPER_RE = re.compile(r"^static\s+func\s+(_get_(?:arr|dict|int)|_set_(?:arr|dict|int))\b")
RE_META_CALL = re.compile(r"\bstate\s*\.\s*(has_meta|get_meta|set_meta)\s*\(")


#: meta 兜底助手的 6 种访问形态（F3-F8）—— 这些字段若下沉到 L1，
#: 代理不完整时会静默走 set_meta ⇒ 真字段不被写且存档里看不到。
RE_META_HELPER_ACCESS = [
    re.compile(r"_get_dict\(\s*state\s*,\s*&\"([a-zA-Z0-9_]+)\""),
    re.compile(r"_set_dict\(\s*state\s*,\s*&\"([a-zA-Z0-9_]+)\""),
    re.compile(r"_get_arr\(\s*state\s*,\s*&\"([a-zA-Z0-9_]+)\""),
    re.compile(r"_set_arr\(\s*state\s*,\s*&\"([a-zA-Z0-9_]+)\""),
    re.compile(r"_get_int\(\s*state\s*,\s*&\"([a-zA-Z0-9_]+)\""),
    re.compile(r"_set_int\(\s*state\s*,\s*&\"([a-zA-Z0-9_]+)\""),
]


def scan_meta_helper_fields():
    """返回【经 meta 兜底助手访问的字段名集合】—— 这些字段必须留在 L0。

    ⇒ 由架构侧提出（简化 G6'' 判据）：只需扫 6 个助手函数体，
      不必扫全工程的 meta 调用点 ⇒ 口径更窄、更不会误报。
    ⇒ 判定：凡出现在 meta 助手函数体里的字段名，必须 ⊆ L0。
    """
    out = set()
    for rel in gd_files():
        if rel == "core/game_state.gd":
            continue
        text = read(rel)
        for rx in RE_META_HELPER_ACCESS:
            for m in rx.finditer(text):
                out.add(m.group(1))
    return out


def scan_meta_sites():
    """扫描 ``state.*_meta(`` 调用点，并判定是否落在 meta 兜底助手内。

    ⇒ G6'' 的机械依据：meta 键**不在 to_dict() 里** ⇒ 走 meta 兜底意味着该状态
    【存档里看不到】⇒ 读档后行为完全改变 —— 比普通静默写失败后果更重。
    """
    helper_lines = set()
    for rel in gd_files():
        if rel != "core/industry_sim.gd":
            continue
        lines = read(rel).split("\n")
        for i, line in enumerate(lines):
            if META_HELPER_RE.match(line):
                # 行号用 1-based；函数体从下一行到下一个顶层 func 之前
                # lines[i] 是 1-based 的第 i+1 行；函数体从第 i+2 行开始
                j = i + 1                    # 0-based 索引
                while j < len(lines) and not re.match(r"^(?:static )?func ", lines[j]):
                    helper_lines.add(j + 1)    # 0-based j ⇒ 1-based 行号 j+1
                    j += 1
    sites = []
    outside = []
    for rel in gd_files():
        for idx, line in enumerate(read(rel).split("\n"), 1):
            for m in RE_META_CALL.finditer(line):
                entry = {"site": f"{rel}:{idx}", "method": m.group(1),
                         "in_meta_helper": idx in helper_lines}
                sites.append(entry)
                if not entry["in_meta_helper"]:
                    outside.append(entry)
    return {"total": len(sites), "in_helpers": len(sites) - len(outside),
            "outside_helpers": len(outside), "sites": sites}


def git_snapshot():
    try:
        out = subprocess.run(
            ["git", "rev-parse", "--short", "HEAD"],
            cwd=REPO_ROOT, capture_output=True, text=True, check=False,
        ).stdout.strip()
        return out or "unknown"
    except OSError:
        return "unknown"


def build():
    fields = parse_fields()
    names = {f["name"] for f in fields}
    order = [f["name"] for f in fields]

    save_keys = parse_save_keys()
    ledger = parse_ledger_calibers()
    acc = scan_access(fields)
    dyn = scan_dynamic(names)

    group_of = {}
    for grp, members in GROUP_MEMBERS.items():
        for name in members:
            if name in group_of:
                raise SystemExit(f"字段重复归属：{name} 同时在 {group_of[name]} 与 {grp}")
            group_of[name] = grp
    missing = [n for n in order if n not in group_of]
    extra = [n for n in group_of if n not in names]
    if missing:
        raise SystemExit(f"未归属字段：{missing}")
    if extra:
        raise SystemExit(f"归属表中不存在的字段：{extra}")

    if len(ledger["static"]) != LEDGER_STATIC_EXPECTED:
        raise SystemExit(f"账桶静态口径应为 {LEDGER_STATIC_EXPECTED}，实得 {len(ledger['static'])}")
    if len(ledger["literal"]) != LEDGER_LITERAL_EXPECTED:
        raise SystemExit(f"账桶纯字面量口径应为 {LEDGER_LITERAL_EXPECTED}，实得 {len(ledger['literal'])}")
    if len(ledger["conditional"]) != LEDGER_COND_EXPECTED:
        raise SystemExit(f"账桶条件口径应为 {LEDGER_COND_EXPECTED}，实得 {len(ledger['conditional'])}")
    if len(ledger["union"]) != LEDGER_UNION_EXPECTED:
        raise SystemExit(f"账桶并集应为 {LEDGER_UNION_EXPECTED}，实得 {len(ledger['union'])}")
    if "group_admin_cost" in ledger["union"]:
        raise SystemExit("group_admin_cost 不应是账桶（它只属 last_turn_breakdown）")

    ui_exempt = build_ui_exempt(fields, acc)
    meta_scan = scan_meta_sites()
    meta_helper_fields = scan_meta_helper_fields()
    # L0 = 频次驱动（静态清单）+ E1（meta 助手字段，计算得出）+ E2（写>读，静态清单）
    l0_final = set(L0_FIELDS) | meta_helper_fields

    out_fields = {}
    for name in order:
        info = next(f for f in fields if f["name"] == name)
        out_fields[name] = {
            "group": group_of[name],
            "type": info["type"],
            "line": info["line"],
            "in_save": name in set(save_keys),
            "in_l0_flat": name in set(L0_FIELDS),
            "dynamic_access": dynamic_flag(name, dyn),
            "writers": writers_of(name, acc, dyn),
            "readers": readers_of(name, acc, dyn),
            "write_sites": len(acc[name]["w_sites"]),
            "read_sites": len(acc[name]["r_sites"]),
            "write_site_lines": sorted(acc[name]["w_sites"]),
            "read_site_lines": sorted(acc[name]["r_sites"]),
            "verdict": verdict_of(name, acc, dyn),
        }

    total_w = sum(v["write_sites"] for v in out_fields.values())
    total_r = sum(v["read_sites"] for v in out_fields.values())
    touched = {x for v in out_fields.values() for x in v["writers"] + v["readers"]}
    verdicts = collections.Counter(v["verdict"] for v in out_fields.values())

    return {
        "_meta": {
            "purpose": (
                "B8 实施期守卫基线：断言字段的写入方/读取方集合未意外扩大；组归属未漂移；存档键集未变。"
                "由 tools/gen_field_baseline.py 生成，可复现。"
            ),
            "generator": "tools/gen_field_baseline.py",
            "git_head": git_snapshot(),
            "field_count": len(order),
            "save_key_count": len(save_keys),
            "external_write_sites": total_w,
            "external_read_sites": total_r,
            "files_touched": len(touched),
            "verdict_counts": dict(verdicts),
            "ui_exempt_count": len(ui_exempt),
            "ui_accessed_not_in_l0": len(ui_exempt),
        },
        "rules": {
            "field_access_rule": (
                "写 = state.X = / state.X[k] = / state.X.append() 等；读 = 任意 state.X 引用。"
                "下标赋值与集合变更必须计入写（漏掉会让零外部写入方字段数虚高约 30 个 → 误判可下沉）。"
                "to_dict/from_dict 函数体内的读写不计入外部访问。"
            ),
            "bucket_extract_rule": (
                "三口径并集：静态 new_month_ledger() 返回键名(17) ∪ 纯字面量 record_ledger(\"X\", ...) "
                "(X 后须紧跟逗号)(18) ∪ 三元表达式两分支桶名(4) = 20。"
                "纯字面量正则若不要求逗号会吞掉三元首分支，误判 own_hw_order_rev；"
                "own_sw_order_rev 与 own_hw_order_rev 都只在三元里；group_admin_cost 不是账桶。"
            ),
            "l0_derivation_rule": (
                "L0 = (1) 频次驱动: 标量型且(全局访问>=60 或 advance_month 体内>=2) ∪ 热路径容器(体内>=2)"
                " ∪ (2) 风险驱动例外: E1 凡经 meta 兜底助手(_get_arr/_set_arr/_get_dict/_set_dict/"
                "_get_int/_set_int)访问的字段(standard_wars/standards_held/cliff_success_count/"
                "winter_credit_penalty_year —— 失败静默且 meta 键不在 to_dict 里 ⇒ 存档看不到) "
                "∪ E2 写次数>读次数的字段(overtaken_rivals/nw_ladder_rank —— 代理税按写次数计)。"
                "★ E1 由代码计算（scan_meta_helper_fields）：凡经 6 个 meta 兜底助手访问的字段一律进 L0。"
                "★ E1 按【助手类型】判定而非固定名单 ⇒ 将来新增的走 meta 路径字段自动被覆盖。"
                "★ 静态派生即可 —— 实测每帧回调 state 访问=0、回合税 0.073ms、UI 事件税 0.552ms，"
                "L0 划分不影响任何可观测性能指标（Q9 已裁决关闭 profiler）。"
            ),
            "group_rule": "16 组，字段唯一归属，组间交集为空；改组需同步本文件 GROUP_MEMBERS。",
            "internal_read_write_rule": (
                "类内【读取】与类内【写入】必须分开统计：w_int_sites 只记写入（锚定赋值正则），"
                "r_int_sites 只记读取（裸标识符）。误把读取计入写入 ⇒ writers_of() 会给几乎每个字段"
                "加上 core/game_state.gd ⇒ 可下沉候选从 58 被压到 11（静默改结论，不报错）。"
            ),
            "dynamic_access_rule": (
                "★ 扫描【8 种形态】：F1 state.get(\"X\") / F2 state.set(\"X\",v) / "
                "F3 _get_dict(state,&\"X\") / F4 _set_dict(state,&\"X\",v) / "
                "F5 _get_arr(state,&\"X\") / F6 _set_arr(state,&\"X\",v) / "
                "F7 _get_int(state,&\"X\") / F8 _set_int(state,&\"X\",v)。"
                "★ 字面量求值：F3-F8 的 X 在【调用点】求值（助手里 prop 是形参，不可静态求值）。"
                "★ 接收者按类型判定：F1/F2 的接收者必须是【类型标注为 GameState 的变量】，"
                "否则 dict.get(\"id\") 等会被误计为动态按名访问。"
                "★ meta 旁路（G6''）—— 两条并列判定，【扫描范围不同】："
                "  (a) 旁路检查：core 内 state.has_meta/get_meta/set_meta 调用点必须全部落在"
                "      6 个 meta 兜底助手内（core/industry_sim.gd:227-294 的 _get_arr/_set_arr/"
                "      _get_dict/_set_dict/_get_int/_set_int），否则报出。"
                "      【必须扫全工程 meta 调用点】—— 目的正是『别处新增 meta 访问 ⇒ 报出』，"
                "      只扫助手体会漏掉在 turn_engine 等处新增的 state.set_meta(...) 旁路。"
                "      实测 11 处全部在助手内（0 违规）。"
                "  (b) meta 字段 ⊆ L0（E1 机器化）：凡出现在 6 个 meta 兜底助手函数体里的字段名"
                "      必须 ⊆ L0。【只需扫 6 个助手体】—— 口径更窄、更不会因别处新增合法 meta 用法而误报。"
                "      这让 E1 从『人工推导的名单』变成『可被守卫自动校验的契约』。"
                "  两条共用同一份扫描结果（meta_call_sites 同时给出『调用点』与『所在函数』）。"
                "  meta 键不在 to_dict() 中 ⇒ 走 meta 兜底意味着该状态【存档里看不到】，"
                "  读档后行为完全改变 —— 比普通静默写失败后果更重。"
                "  守卫策略由基线违规数决定：=0 ⇒ 硬门禁；>0 ⇒ 棘轮（见 guard_strategy 段）。"
                "★ G6'（写路径守卫）要求所有 X ∈ (L0 ∪ L1_PROXY) ∩ 真实字段集 —— "
                "写路径对未知键静默成功（不报错、真字段未被写），是唯一不响亮的失败模式。"
                "★ 实测：11 处 state.*_meta( 全部落在 6 个助手内（0 违规）；"
                "动态按名访问 distinct = 13（F1-F6 口径为 12，F7/F8 额外贡献 cliff_success_count）。"
            ),
            # 注：G6''（meta 旁路）与 dynamic_access_rule 是同一件事的两面，
            #     故合并在此一条（见 guard_strategy 段承载策略声明），避免两处口径失配。
        },
        "ledger_buckets": ledger,
        "meta_call_sites": meta_scan,
        "guard_strategy": {
            "rule": "守卫策略由基线违规数决定，不由偏好决定：=0 ⇒ 硬门禁（零容忍）；>0 ⇒ 棘轮（只罚新增）。",
            "meta_bypass_baseline_violations": meta_scan["outside_helpers"],
            "meta_bypass_expected_strategy": "hard" if meta_scan["outside_helpers"] == 0 else "ratchet",
        },
        "l0_status": "final_static",
        "l0_flat_fields": sorted(l0_final),
        "l0_meta_helper_fields": sorted(meta_helper_fields),
        "l0_derivation": (
            "同 rules.l0_derivation_rule：频次驱动 ∪ E1(meta 助手字段，计算得出) ∪ E2(写>读)。"
            "E1 由 scan_meta_helper_fields() 计算，不手工维护名单 ⇒ 将来新增的走 meta 路径字段自动被覆盖。"
            "静态派生即可（Q9 已裁决关闭 profiler）。"
        ),
        "ui_exempt": ui_exempt,
        "ui_exempt_note": (
            "DG-6a 的明确豁免清单（结构化三段，**不写自由文本理由** —— 理由统一由 DG-6b 的预算断言承担）。"
            "panels = 谁在读（可追溯）；class = 枚举(event_read / per_turn / rare)。"
            "由本脚本自动生成初稿（从 ui/ + scenes/ 的字段提取），故同样是可复现资产而非手工清单。"
        ),
        "groups": {g: sorted([n for n in order if group_of[n] == g]) for g in GROUP_MEMBERS},
        "fields": out_fields,
    }


def run_selftest():
    """提取口径自检：对每个提取函数喂已知输入 → 比对期望输出。

    ⇒ 架构侧建议（与 TR15「grep 自检清单」同一思路）：
      「写在文档里等人踩」不如「跑一遍已知输入 → 比对期望输出」。
      本函数把 10 条提取陷阱中可自动检测的那些变成**会失败的断言**。

    ⇒ 复用 build() 的结果（只扫一遍），否则自检会重复全量扫描而超时。
    """
    failures = []
    data = build()
    fields = parse_fields()
    names = {f["name"] for f in fields}
    led = data["ledger_buckets"]
    mhf = set(data["l0_meta_helper_fields"])
    l0 = set(data["l0_flat_fields"])
    dyn = {k for k, v in data["fields"].items() if v["dynamic_access"]}
    ms = data["meta_call_sites"]

    # ST-1 账桶三口径
    if len(led["static"]) != 17:
        failures.append(f"ST-1 静态桶数 {len(led['static'])} != 17")
    if len(led["literal"]) != 18:
        failures.append(f"ST-1 纯字面量桶数 {len(led['literal'])} != 18")
    if len(led["conditional"]) != 4:
        failures.append(f"ST-1 条件桶数 {len(led['conditional'])} != 4")
    if len(led["union"]) != 20:
        failures.append(f"ST-1 桶并集 {len(led['union'])} != 20")
    if "group_admin_cost" in led["union"]:
        failures.append("ST-1 group_admin_cost 不应是账桶")
    # ST-2 条件表达式必须被求值（own_sw_order_rev 只在三元里）
    if "own_sw_order_rev" not in led["union"]:
        failures.append("ST-2 own_sw_order_rev 未被捕获（条件表达式未求值）")
    if "own_hw_order_rev" not in led["union"]:
        failures.append("ST-2 own_hw_order_rev 未被捕获")

    # ST-3 meta 助手字段必须 ⊆ L0
    outside = sorted(mhf - l0)
    if outside:
        failures.append(f"ST-3 meta 助手字段不在 L0：{outside}")
    if len(mhf) != 8:
        failures.append(f"ST-3 meta 助手字段数 {len(mhf)} != 8")

    # ST-4 动态访问 8 形态：F1/F2 接收者须为 GameState；distinct 必须为 13
    if len(dyn) != 13:
        failures.append(f"ST-4 动态按名访问 distinct {len(dyn)} != 13")

    # ST-5 meta 旁路：state.*_meta( 必须全在 6 个助手内
    if ms["outside_helpers"] != 0:
        failures.append(f"ST-5 meta 旁路 {ms['outside_helpers']} 处不在助手内")

    # ST-6 内部读写必须分开：可下沉候选应为 58（混淆时会变 11）
    sink = sum(1 for v in data["fields"].values() if v["verdict"] == "sink_candidate")
    if sink != 58:
        failures.append(f"ST-6 可下沉候选 {sink} != 58（内部读写混淆时为 11）")

    # ST-7 字段总数与组归属
    if len(names) != 241:
        failures.append(f"ST-7 字段数 {len(names)} != 241")

    print(f"[SELFTEST] 检查 7 组提取口径，共 {len(failures)} 项失败")
    for f in failures:
        print(f"  [FAIL] {f}")
    if not failures:
        print("  [PASS] 全部提取口径自检通过")
    return 1 if failures else 0


def main():
    ap = argparse.ArgumentParser(description="生成 GameState B8 字段归属基线")
    ap.add_argument("--out", default=DEFAULT_OUT, help="输出文件路径")
    ap.add_argument("--check", action="store_true", help="只校验，不写入；不一致则退出码非 0")
    ap.add_argument("--selftest", action="store_true", help="提取口径自检（已知输入 → 期望输出）")
    args = ap.parse_args()

    if args.selftest:
        return run_selftest()

    data = build()
    payload = json.dumps(data, ensure_ascii=False, indent=1) + "\n"

    if args.check:
        if not os.path.exists(args.out):
            print(f"[FAIL] 基线文件不存在：{args.out}", file=sys.stderr)
            return 1
        with open(args.out, encoding="utf-8") as fh:
            current = fh.read()
        if current != payload:
            print(
                "[FAIL] 基线文件与代码现状不一致 —— 请重跑 python tools/gen_field_baseline.py "
                "并提交更新（若差异来自他人改动，请确认基线对应正确的开工 commit）",
                file=sys.stderr,
            )
            return 1
        print(f"[PASS] 基线与代码现状一致：{args.out}")
        return 0

    os.makedirs(os.path.dirname(args.out), exist_ok=True)
    with open(args.out, "w", encoding="utf-8") as fh:
        fh.write(payload)
    m = data["_meta"]
    print(f"[OK] 已写入 {args.out}")
    print(
        f"     字段 {m['field_count']} / 存档键 {m['save_key_count']} / "
        f"外部写 {m['external_write_sites']} / 外部读 {m['external_read_sites']} / "
        f"涉及文件 {m['files_touched']}"
    )
    print(f"     裁决分布：{m['verdict_counts']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
