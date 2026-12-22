#!/usr/bin/env python3
"""
godot_docs_to_md.py - Convert Godot's class reference XML into clean, LLM-friendly files.

Godot keeps its API reference as XML in its source repository:
    doc/classes/*.xml                 (core classes)
    modules/*/doc_classes/*.xml       (module classes: GDScript, CSG, Navigation, ...)
    platform/*/doc_classes/*.xml      (platform singletons, export classes)

This script turns those into:
    <out>/classes/<ClassName>.md    one Markdown file per class (best for RAG folders)
    <out>/INDEX.md                  every class with its one-line summary + inheritance
    <out>/godot_api.jsonl           (optional) one JSON record per class member, for
                                    custom embedding pipelines

Get the XML (pick the tag that matches YOUR Godot version):
    git clone --depth 1 --branch 4.7.2-stable --filter=blob:none --sparse \
        https://github.com/godotengine/godot.git godot-src
    cd godot-src
    git sparse-checkout set --no-cone 'doc/classes/*' 'modules/*/doc_classes/*' 'platform/*/doc_classes/*'

Usage:
    python godot_docs_to_md.py godot-src godot_api_docs
    python godot_docs_to_md.py godot-src godot_api_docs --jsonl --keep-csharp

Pure standard library, Python 3.8+.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path

DOCS_URL = "https://docs.godotengine.org/en/stable"

# --------------------------------------------------------------------------- progress


class Progress:
    """Console progress: stage name, counts, percentage, elapsed time, and log lines."""

    def __init__(self, quiet: bool = False):
        self.quiet = quiet
        self.t0 = time.time()
        self.stage = ""
        self.total = 0
        self.done = 0
        self.warnings = 0

    def begin(self, stage: str, total: int) -> None:
        self.stage, self.total, self.done = stage, total, 0
        self.log(f"=== Stage: {stage} ({total} items) ===")

    def step(self, current: str) -> None:
        self.done += 1
        if self.quiet:
            return
        pct = (self.done / self.total * 100.0) if self.total else 100.0
        bar_len = 30
        filled = int(bar_len * pct / 100.0)
        bar = "#" * filled + "-" * (bar_len - filled)
        line = f"\r[{bar}] {pct:5.1f}%  {self.done}/{self.total}  {self.stage}: {current[:40]:<40}"
        sys.stdout.write(line)
        sys.stdout.flush()
        if self.done == self.total:
            sys.stdout.write("\n")

    def log(self, msg: str) -> None:
        elapsed = time.time() - self.t0
        sys.stdout.write(f"[{elapsed:7.2f}s] {msg}\n")
        sys.stdout.flush()

    def warn(self, msg: str) -> None:
        self.warnings += 1
        if not self.quiet:
            sys.stdout.write("\n")
        self.log(f"WARNING: {msg}")


# --------------------------------------------------------------------------- BBCode -> Markdown

_CODEBLOCKS_RE = re.compile(r"\[codeblocks\](.*?)\[/codeblocks\]", re.S)
_CODEBLOCK_RE = re.compile(r"\[codeblock(?:\s+lang=(\w+))?[^\]]*\](.*?)\[/codeblock\]", re.S)
_LANG_BLOCK_RE = re.compile(r"\[(gdscript|csharp)[^\]]*\](.*?)\[/\1\]", re.S)
_REF_RE = re.compile(
    r"\[(method|member|signal|constant|enum|annotation|constructor|operator|theme_item)\s+([^\]]+)\]"
)
_PARAM_RE = re.compile(r"\[param\s+([^\]]+)\]")
_URL_RE = re.compile(r"\[url=([^\]]+)\](.*?)\[/url\]", re.S)
_BARE_URL_RE = re.compile(r"\[url\](.*?)\[/url\]", re.S)
_CLASS_REF_RE = re.compile(r"\[([A-Z@][A-Za-z0-9_]*)\]")


def _dedent_block(code: str) -> str:
    lines = code.strip("\n").rstrip().split("\n")
    # XML descriptions are indented with tabs; strip the common leading whitespace.
    indents = [len(l) - len(l.lstrip("\t ")) for l in lines if l.strip()]
    cut = min(indents) if indents else 0
    return "\n".join(l[cut:] if len(l) >= cut else l.lstrip() for l in lines).replace("\t", "    ")


def bbcode_to_md(text: str | None, keep_csharp: bool) -> str:
    if not text:
        return ""
    text = text.replace("$DOCS_URL", DOCS_URL)
    stash: list[str] = []  # code blocks are protected from inline replacements

    def keep(s: str) -> str:
        stash.append(s)
        return f"\x00{len(stash) - 1}\x00"

    def codeblocks(m: re.Match) -> str:
        out = []
        for lm in _LANG_BLOCK_RE.finditer(m.group(1)):
            lang, code = lm.group(1), lm.group(2)
            if lang == "csharp" and not keep_csharp:
                continue
            out.append(f"\n```{lang}\n{_dedent_block(code)}\n```\n")
        return keep("".join(out))

    def codeblock(m: re.Match) -> str:
        lang = m.group(1) or "gdscript"
        if lang == "csharp" and not keep_csharp:
            return ""
        return keep(f"\n```{lang}\n{_dedent_block(m.group(2))}\n```\n")

    text = _CODEBLOCKS_RE.sub(codeblocks, text)
    text = _CODEBLOCK_RE.sub(codeblock, text)
    text = re.sub(r"\[code\](.*?)\[/code\]", lambda m: keep(f"`{m.group(1)}`"), text, flags=re.S)

    # Normalise whitespace of the prose (XML indentation) line by line.
    # Each XML line is its own paragraph, so make that explicit for Markdown renderers.
    text = "\n\n".join(line.strip() for line in text.split("\n") if line.strip())

    text = _REF_RE.sub(lambda m: f"`{m.group(2)}`", text)
    text = _PARAM_RE.sub(lambda m: f"`{m.group(1)}`", text)
    text = _URL_RE.sub(lambda m: f"[{m.group(2)}]({m.group(1)})", text)
    text = _BARE_URL_RE.sub(lambda m: f"<{m.group(1)}>", text)
    replacements = {
        "[b]": "**", "[/b]": "**", "[i]": "*", "[/i]": "*", "[u]": "", "[/u]": "",
        "[kbd]": "`", "[/kbd]": "`", "[br]": "  \n", "[lb]": "[", "[rb]": "]",
        "[center]": "", "[/center]": "", "[s]": "~~", "[/s]": "~~",
    }
    for k, v in replacements.items():
        text = text.replace(k, v)
    text = re.sub(r"\[/?(color|font|img)[^\]]*\]", "", text)
    text = _CLASS_REF_RE.sub(lambda m: f"`{m.group(1)}`", text)

    text = re.sub(r"\x00(\d+)\x00", lambda m: stash[int(m.group(1))], text)
    text = re.sub(r"\n{3,}", "\n\n", text)
    return text.strip()


# --------------------------------------------------------------------------- XML parsing


def type_of(el: ET.Element | None) -> str:
    if el is None:
        return "void"
    t = el.get("type", "void")
    if el.get("enum"):
        t = el.get("enum")
    return t


def params_sig(method: ET.Element) -> str:
    parts = []
    for p in sorted(method.findall("param"), key=lambda e: int(e.get("index", "0"))):
        s = f"{p.get('name')}: {type_of(p)}"
        if p.get("default") is not None:
            s += f" = {p.get('default')}"
        parts.append(s)
    if "vararg" in (method.get("qualifiers") or ""):
        parts.append("...")
    return ", ".join(parts)


def status_tags(el: ET.Element, keep_csharp: bool) -> str:
    tags = []
    if el.get("deprecated") is not None:
        note = bbcode_to_md(el.get("deprecated"), keep_csharp)
        tags.append(f"**Deprecated.** {note}".strip())
    if el.get("experimental") is not None:
        note = bbcode_to_md(el.get("experimental"), keep_csharp)
        tags.append(f"**Experimental.** {note}".strip())
    return "\n\n".join(tags)


def parse_class(path: Path, keep_csharp: bool) -> dict:
    root = ET.parse(path).getroot()
    c: dict = {
        "name": root.get("name"),
        "inherits": root.get("inherits"),
        "brief": bbcode_to_md(root.findtext("brief_description"), keep_csharp),
        "description": bbcode_to_md(root.findtext("description"), keep_csharp),
        "status": status_tags(root, keep_csharp),
        "source": str(path),
        "tutorials": [(l.get("title") or l.text, (l.text or "").replace("$DOCS_URL", DOCS_URL))
                      for l in root.findall("tutorials/link")],
        "members": [], "methods": [], "signals": [], "constants": [],
        "constructors": [], "operators": [], "annotations": [], "theme_items": [],
    }
    for m in root.findall("members/member"):
        c["members"].append({
            "name": m.get("name"), "type": type_of(m), "default": m.get("default"),
            "setter": m.get("setter"), "getter": m.get("getter"),
            "desc": bbcode_to_md(m.text, keep_csharp), "status": status_tags(m, keep_csharp),
        })
    for section, key in (("methods/method", "methods"), ("constructors/constructor", "constructors"),
                         ("operators/operator", "operators"), ("annotations/annotation", "annotations")):
        for m in root.findall(section):
            c[key].append({
                "name": m.get("name"), "return": type_of(m.find("return")),
                "params": params_sig(m), "qualifiers": m.get("qualifiers") or "",
                "desc": bbcode_to_md(m.findtext("description"), keep_csharp),
                "status": status_tags(m, keep_csharp),
            })
    for s in root.findall("signals/signal"):
        c["signals"].append({
            "name": s.get("name"), "params": params_sig(s),
            "desc": bbcode_to_md(s.findtext("description"), keep_csharp),
            "status": status_tags(s, keep_csharp),
        })
    for k in root.findall("constants/constant"):
        c["constants"].append({
            "name": k.get("name"), "value": k.get("value"), "enum": k.get("enum"),
            "bitfield": k.get("is_bitfield") == "true",
            "desc": bbcode_to_md(k.text, keep_csharp), "status": status_tags(k, keep_csharp),
        })
    for t in root.findall("theme_items/theme_item"):
        c["theme_items"].append({
            "name": t.get("name"), "type": t.get("type"), "data_type": t.get("data_type"),
            "default": t.get("default"), "desc": bbcode_to_md(t.text, keep_csharp),
        })
    return c


# --------------------------------------------------------------------------- Markdown output


def inheritance_chain(name: str, classes: dict) -> list[str]:
    chain, cur, seen = [], classes.get(name, {}).get("inherits"), set()
    while cur and cur not in seen:
        seen.add(cur)
        chain.append(cur)
        cur = classes.get(cur, {}).get("inherits")
    return chain


def render_class(c: dict, classes: dict, children: dict, version: str) -> str:
    name = c["name"]
    out = [f"# {name}", ""]
    out.append(f"*Godot {version} class reference*" if version else "*Godot class reference*")
    out.append("")
    chain = inheritance_chain(name, classes)
    if chain:
        out.append("**Inherits:** " + " < ".join(chain))
    kids = sorted(children.get(name, []))
    if kids:
        out.append("**Inherited by:** " + ", ".join(kids))
    if chain or kids:
        out.append("")
    if c["status"]:
        out += [c["status"], ""]
    if c["brief"]:
        out += [c["brief"], ""]
    if c["description"]:
        out += ["## Description", "", c["description"], ""]
    if c["tutorials"]:
        out += ["## Tutorials", ""]
        out += [f"- [{t}]({u})" for t, u in c["tutorials"]]
        out.append("")

    def section(title, items, header_fn, body_key="desc"):
        if not items:
            return
        out.extend([f"## {title}", ""])
        for it in items:
            out.append(f"### {header_fn(it)}")
            out.append("")
            if it.get("status"):
                out.extend([it["status"], ""])
            body = it.get(body_key) or ""
            out.extend([body if body else "*No description.*", ""])

    def prop_header(m):
        s = f"`{m['name']}: {m['type']}`"
        if m["default"] is not None:
            s += f" = `{m['default']}`"
        return s

    def meth_header(m):
        q = f" {m['qualifiers']}" if m["qualifiers"] else ""
        return f"`{m['name']}({m['params']}) -> {m['return']}`{q}"

    section("Properties", c["members"], prop_header)
    section("Constructors", c["constructors"], meth_header)
    section("Methods", c["methods"], meth_header)
    section("Operators", c["operators"], meth_header)
    section("Signals", c["signals"], lambda s: f"`{s['name']}({s['params']})`")
    section("Annotations", c["annotations"], meth_header)

    if c["constants"]:
        out += ["## Constants and Enums", ""]
        groups: dict[str, list] = {}
        for k in c["constants"]:
            groups.setdefault(k["enum"] or "", []).append(k)
        for enum, ks in groups.items():
            if enum:
                kind = "flags" if any(k["bitfield"] for k in ks) else "enum"
                out += [f"### {kind} `{enum}`", ""]
            else:
                out += ["### Constants", ""]
            for k in ks:
                line = f"- `{k['name']} = {k['value']}`"
                if k["desc"]:
                    line += " - " + k["desc"].replace("\n", " ")
                out.append(line)
            out.append("")

    if c["theme_items"]:
        out += ["## Theme Items", ""]
        for t in c["theme_items"]:
            d = f" = `{t['default']}`" if t["default"] is not None else ""
            desc = (" - " + t["desc"].replace("\n", " ")) if t["desc"] else ""
            out.append(f"- **{t['data_type']}** `{t['name']}: {t['type']}`{d}{desc}")
        out.append("")
    return "\n".join(out).rstrip() + "\n"


def jsonl_records(c: dict, version: str):
    base = {"godot_version": version, "class": c["name"], "inherits": c["inherits"]}
    yield {**base, "kind": "class", "name": c["name"],
           "text": f"{c['name']} (inherits {c['inherits']}): {c['brief']}\n\n{c['description']}"}
    for m in c["members"]:
        yield {**base, "kind": "property", "name": m["name"],
               "text": f"{c['name']}.{m['name']}: {m['type']} = {m['default']}\n{m['desc']}"}
    for m in c["methods"] + c["constructors"]:
        yield {**base, "kind": "method", "name": m["name"],
               "text": f"{c['name']}.{m['name']}({m['params']}) -> {m['return']}\n{m['desc']}"}
    for s in c["signals"]:
        yield {**base, "kind": "signal", "name": s["name"],
               "text": f"signal {c['name']}.{s['name']}({s['params']})\n{s['desc']}"}
    for k in c["constants"]:
        yield {**base, "kind": "constant", "name": k["name"],
               "text": f"{c['name']}.{k['name']} = {k['value']} (enum {k['enum']})\n{k['desc']}"}


# --------------------------------------------------------------------------- main


def find_xml(src: Path) -> list[Path]:
    if src.is_file():
        return [src]
    patterns = ["doc/classes/*.xml", "modules/*/doc_classes/*.xml", "platform/*/doc_classes/*.xml"]
    files = [p for pat in patterns for p in src.glob(pat)]
    if not files:  # a plain folder of XML files
        files = list(src.rglob("*.xml"))
    return sorted(set(files))


def detect_version(src: Path) -> str:
    vp = src / "version.py"
    if not vp.exists():
        return ""
    txt = vp.read_text(encoding="utf-8", errors="ignore")
    get = lambda k: (re.search(rf'^{k}\s*=\s*"?([^"\n]+)"?', txt, re.M) or [None, ""])[1]
    v = f"{get('major')}.{get('minor')}"
    patch = get("patch")
    if patch and patch != "0":
        v += f".{patch}"
    status = get("status")
    return f"{v}-{status}" if status else v


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("source", type=Path, help="Godot source root (or a folder of class XML files)")
    ap.add_argument("output", type=Path, help="Output folder")
    ap.add_argument("--jsonl", action="store_true", help="Also write godot_api.jsonl (one record per member)")
    ap.add_argument("--keep-csharp", action="store_true", help="Keep C# code examples (default: GDScript only)")
    ap.add_argument("--version", default=None, help="Version label to stamp in files (auto-detected from version.py)")
    ap.add_argument("--quiet", action="store_true", help="No progress bar, only stage logs")
    args = ap.parse_args()

    prog = Progress(args.quiet)
    version = args.version if args.version is not None else detect_version(args.source)
    prog.log(f"Source: {args.source.resolve()}")
    prog.log(f"Output: {args.output.resolve()}")
    prog.log(f"Godot version label: {version or '(unknown)'}")

    # Stage 1: discover
    files = find_xml(args.source)
    prog.log(f"Found {len(files)} XML files")
    if not files:
        prog.log("Nothing to do - check the source path (see --help for how to fetch the XML).")
        return 1

    # Stage 2: parse
    classes: dict[str, dict] = {}
    prog.begin("Parsing XML", len(files))
    for f in files:
        try:
            c = parse_class(f, args.keep_csharp)
            if c["name"] in classes:
                prog.warn(f"Duplicate class {c['name']} in {f} (keeping first)")
            else:
                classes[c["name"]] = c
        except ET.ParseError as e:
            prog.warn(f"Could not parse {f}: {e}")
        prog.step(f.stem)

    children: dict[str, list] = {}
    for c in classes.values():
        if c["inherits"]:
            children.setdefault(c["inherits"], []).append(c["name"])

    # Stage 3: write per-class Markdown
    out_classes = args.output / "classes"
    out_classes.mkdir(parents=True, exist_ok=True)
    prog.begin("Writing Markdown", len(classes))
    total_bytes = 0
    for name in sorted(classes):
        md = render_class(classes[name], classes, children, version)
        safe = re.sub(r"[^A-Za-z0-9_@.-]", "_", name)
        (out_classes / f"{safe}.md").write_text(md, encoding="utf-8")
        total_bytes += len(md.encode("utf-8"))
        prog.step(name)
    prog.log(f"Wrote {len(classes)} class files ({total_bytes / 1_048_576:.1f} MB)")

    # Stage 4: index
    prog.begin("Writing index", 1)
    lines = [f"# Godot {version} API index".replace("  ", " "), "",
             f"{len(classes)} classes. Each links to classes/<Name>.md.", ""]
    for name in sorted(classes, key=str.lower):
        c = classes[name]
        inh = f" *(inherits {c['inherits']})*" if c["inherits"] else ""
        brief = c["brief"].replace("\n", " ")
        lines.append(f"- [{name}](classes/{name}.md){inh} - {brief}")
    (args.output / "INDEX.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    prog.step("INDEX.md")

    # Stage 5: optional JSONL
    if args.jsonl:
        prog.begin("Writing JSONL", len(classes))
        n = 0
        with (args.output / "godot_api.jsonl").open("w", encoding="utf-8") as fh:
            for name in sorted(classes):
                for rec in jsonl_records(classes[name], version):
                    fh.write(json.dumps(rec, ensure_ascii=False) + "\n")
                    n += 1
                prog.step(name)
        prog.log(f"Wrote {n} JSONL records")

    prog.log(f"Done. {len(classes)} classes, {prog.warnings} warnings, {time.time() - prog.t0:.1f}s total.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
