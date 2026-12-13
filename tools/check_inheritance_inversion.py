#!/usr/bin/env python3
"""扫描 Godot 工程中「继承倒置」缺陷：父类脚本调用了只在子类定义的函数。

GDScript 在解析期做静态成员解析，父类脚本看不到子类新增的方法，
因此这类调用会在 --import 阶段直接报 "Parse Error: Function X not found in base self"，
并沿 extends 链向上级联，导致整条场景/测试脚本加载失败。
"""
import re
import sys
from pathlib import Path

ROOT = Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()

EXTENDS_RE = re.compile(r'^\s*extends\s+(?:"([^"]+)"|([A-Za-z_][A-Za-z0-9_]*))', re.M)
FUNC_RE = re.compile(r'^\s*func\s+([A-Za-z_][A-Za-z0-9_]*)\s*\(', re.M)
# 调用形态：identifier(  —— 排除关键字与自身定义
CALL_RE = re.compile(r'(?<![.\w])([a-z_][a-z0-9_]*)\s*\(')
KEYWORDS = {
    "if", "elif", "else", "for", "while", "match", "return", "func", "var",
    "const", "signal", "class", "and", "or", "not", "in", "is", "as", "await",
    "super", "self", "static", "print", "push_error", "push_warning", "assert",
    "break", "continue", "pass", "enum", "extends", "preload", "load", "range",
    "str", "int", "float", "bool", "dict", "array", "type", "void", "true", "false",
    "null", "size", "min", "max", "abs", "len", "clamp", "lerp", "get_node", "call",
    "emit_signal", "connect", "has_method", "free", "queue_free", "instantiate",
    "new", "set", "get", "has", "keys", "values", "append", "pop_front", "sort",
    "sort_custom", "duplicate", "filter", "map", "reduce", "slice", "erase", "clear",
}


def resolve_path(ref: str) -> Path | None:
    p = ROOT / ref.replace("res://", "")
    return p if p.exists() else None


def parse_file(path: Path) -> dict:
    text = path.read_text(encoding="utf-8", errors="replace")
    ext = EXTENDS_RE.search(text)
    parent = None
    if ext:
        if ext.group(1):
            parent = resolve_path(ext.group(1))
        else:
            # class_name 继承：按全局 class_name -> 文件 映射在第二遍解析
            parent = ("class", ext.group(2))
    funcs = set(FUNC_RE.findall(text))
    calls = {c for c in CALL_RE.findall(text) if c not in KEYWORDS}
    return {"path": path, "parent": parent, "funcs": funcs, "calls": calls}


def main() -> int:
    files = sorted(
        [p for p in ROOT.rglob("*.gd") if ".godot" not in p.parts and "builds" not in p.parts]
    )
    infos = {}
    class_map: dict[str, Path] = {}
    for p in files:
        text = p.read_text(encoding="utf-8", errors="replace")
        m = re.search(r'^\s*class_name\s+([A-Za-z_][A-Za-z0-9_]*)', text, re.M)
        if m:
            class_map[m.group(1)] = p

    for p in files:
        infos[p] = parse_file(p)

    # 解析每个文件的祖先链（由近及远）
    def ancestors(path: Path) -> list[Path]:
        chain: list[Path] = []
        cur = infos.get(path)
        seen = {path}
        while cur and cur["parent"] is not None:
            par = cur["parent"]
            nxt = None
            if isinstance(par, tuple):
                nxt = class_map.get(par[1])
            else:
                nxt = par
            if nxt is None or nxt in seen:
                break
            chain.append(nxt)
            seen.add(nxt)
            cur = infos.get(nxt)
        return chain

    # 子孙集合（谁是这个文件的子孙）
    descendants: dict[Path, set[Path]] = {p: set() for p in infos}
    for p in infos:
        for anc in ancestors(p):
            descendants[anc].add(p)

    findings = []
    for p, info in infos.items():
        anc_chain = ancestors(p)
        anc_funcs: set[str] = set()
        for anc in anc_chain:
            anc_funcs |= infos[anc]["funcs"]
        own = info["funcs"]
        # 父类可见集合 = 自身 + 祖先
        visible = own | anc_funcs
        for call in sorted(info["calls"]):
            if call in visible:
                continue
            # 该调用是否定义在某个子孙里？=> 继承倒置
            for desc in descendants[p]:
                if call in infos[desc]["funcs"]:
                    findings.append((p, call, desc))
                    break

    if not findings:
        print("NO INHERITED-INVERSION CALLS FOUND")
        return 0

    print(f"FOUND {len(findings)} inherited-inversion call(s):\n")
    for p, call, desc in findings:
        rel_p = p.relative_to(ROOT)
        rel_d = desc.relative_to(ROOT)
        # 定位调用行
        line_no = None
        for i, line in enumerate(p.read_text(encoding="utf-8", errors="replace").splitlines(), 1):
            code = line.split("#", 1)[0]
            if re.search(rf'(?<![.\w]){re.escape(call)}\s*\(', code):
                line_no = i
                break
        loc = f"{rel_p}:{line_no}" if line_no else str(rel_p)
        print(f"  [{call}]  called in {loc}  ->  defined in subclass {rel_d}")
    return 1


if __name__ == "__main__":
    sys.exit(main())
