#!/usr/bin/env python3
"""Deterministic static, release-consistency, security-redline & ops hygiene auditor for MacOverseas.

Used both in GitHub Actions CI (`--ci`) and by Loop 3 daily audit (`--local-ops`, optional `--prune-worktrees`).
Zero LLM tokens, zero sudo, zero external dependencies.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import plistlib
import re
import struct
import subprocess
import sys
from collections import Counter
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any

DEFAULT_STATE_DIR = Path.home() / ".yushu" / "macoverseas-loop"
OLD_BRAND = "Mac外区伴侣"

README_FILES = ("README.md", "README.ja.md", "README.en.md")
DOWNLOAD_BTN_FILES = (
    "assets/btn-download.png",
    "assets/btn-download-ja.png",
    "assets/btn-download-en.png",
)

FAQ_TOPIC_RULES: list[tuple[str, tuple[str, ...]]] = [
    ("Intel Mac 兼容性", ("intel", "x86", "黑苹果", "hackintosh")),
    ("Apple 智能 / kext / SIP / 资格锁", ("uchg", "schg", "kext", "sip", "greymatter", "apple智能", "apple intelligence")),
    ("小火箭 / Clash / Surge 代理规则冲突", ("小火箭", "shadowrocket", "clash", "surge", "mihomo", "规则", "proxy", "tun")),
    ("系统更新 / 大版本升级与回退", ("更新", "升级", "beta", "27.3", "15.4", "回退", "恢复")),
    ("iPhone 镜像 / iOS App 兼容性", ("ios", "ipad", "iphone", "镜像", "打不开")),
    ("ChatGPT 扩展 / 千问桥接登录与报错", ("chatgpt", "千问", "qwen", "oauth", "桥接", "siri")),
    ("Apple News / 地图 / 出口地区检测", ("apple news", "feed unavailable", "地图", "纯净度", "定位", "出口")),
]


def run_git(repo_dir: Path, args: list[str]) -> tuple[int, str, str]:
    proc = subprocess.run(["git", "-C", str(repo_dir), *args], capture_output=True, text=True, timeout=20)
    return proc.returncode, proc.stdout.strip(), proc.stderr.strip()


def read_png_dimensions(path: Path) -> tuple[int, int] | None:
    try:
        header = path.read_bytes()[:24]
        if len(header) < 24 or header[:8] != b"\x89PNG\r\n\x1a\n":
            return None
        w, h = struct.unpack(">II", header[16:24])
        return w, h
    except Exception:
        return None


def check_rules_ssot(root: Path) -> dict[str, Any]:
    rules_path = root / "rules.json"
    swift_path = root / "Sources" / "GeneratedRules.swift"
    js_path = root / "docs" / "rules.generated.js"
    raw = rules_path.read_bytes()
    expected_sha = hashlib.sha256(raw).hexdigest()

    swift_text = swift_path.read_text(encoding="utf-8")
    js_text = js_path.read_text(encoding="utf-8")
    swift_m = re.search(r'static let sha256 = "([0-9a-f]{64})"', swift_text)
    js_m = re.search(r'MAC_OVERSEAS_RULES_SHA256 = "([0-9a-f]{64})"', js_text)
    swift_sha = swift_m.group(1) if swift_m else ""
    js_sha = js_m.group(1) if js_m else ""

    ok = (swift_sha == expected_sha) and (js_sha == expected_sha)
    return {
        "ok": ok,
        "rules_sha256": expected_sha[:12],
        "swift_matches": swift_sha == expected_sha,
        "js_matches": js_sha == expected_sha,
    }


def check_release_consistency(root: Path) -> dict[str, Any]:
    issues: list[str] = []
    warnings: list[str] = []

    with (root / "Info.plist").open("rb") as f:
        plist = plistlib.load(f)
    version = str(plist.get("CFBundleShortVersionString") or "").strip()
    build = str(plist.get("CFBundleVersion") or "").strip()
    if not version:
        issues.append("Info.plist missing CFBundleShortVersionString")

    prober_text = (root / "Sources" / "NetworkProber.swift").read_text(encoding="utf-8")
    prober_m = re.search(r"MacOverseas/([0-9]+\.[0-9]+\.[0-9]+)", prober_text)
    prober_ver = prober_m.group(1) if prober_m else ""
    if version and prober_ver and prober_ver != version:
        issues.append(f"Sources/NetworkProber.swift version ({prober_ver}) != Info.plist ({version})")

    for rf in README_FILES:
        rp = root / rf
        if not rp.exists():
            issues.append(f"Missing {rf}")
            continue
        txt = rp.read_text(encoding="utf-8")
        if version and f"v{version}" not in txt:
            issues.append(f"{rf} does not mention current version v{version}")
        if OLD_BRAND in txt:
            bad_lines = [
                idx
                for idx, line in enumerate(txt.splitlines(), start=1)
                if OLD_BRAND in line
                and not any(ok_ctx in line for ok_ctx in ("旧版", "older", "旧アプリ", "原名", "formerly"))
            ]
            if bad_lines:
                issues.append(f"{rf} contains unexpected old brand '{OLD_BRAND}' at lines {bad_lines}")
        # Verify every local assets/... image link exists
        for m in re.finditer(r'(?:src="|]\()(\.?/?assets/[^)"\s]+)', txt):
            rel = m.group(1).lstrip("./")
            if not (root / rel).exists():
                issues.append(f"{rf} references missing asset: {rel}")

    # Verify @3x download buttons exist and have 1140x228 dimensions (Lesson L-003)
    for bf in DOWNLOAD_BTN_FILES:
        bp = root / bf
        if not bp.exists():
            issues.append(f"Missing download button asset: {bf}")
            continue
        dims = read_png_dimensions(bp)
        if dims != (1140, 228):
            issues.append(f"{bf} dimensions {dims} != expected (1140, 228)")

    # In full git history checkouts (not shallow CI depth=1), warn if Info.plist version commit is newer than buttons
    rc, cnt_out, _ = run_git(root, ["rev-list", "--count", "HEAD"])
    if rc == 0 and cnt_out.isdigit() and int(cnt_out) > 2:
        _, plist_ts, _ = run_git(root, ["log", "-n", "1", "--format=%ct", "--", "Info.plist"])
        if plist_ts.isdigit():
            for bf in DOWNLOAD_BTN_FILES:
                _, btn_ts, _ = run_git(root, ["log", "-n", "1", "--format=%ct", "--", bf])
                if btn_ts.isdigit() and int(btn_ts) < int(plist_ts):
                    warnings.append(
                        f"{bf} last commit ({btn_ts}) is older than Info.plist ({plist_ts}); verify button shows v{version} (L-003)"
                    )

    return {
        "ok": len(issues) == 0,
        "version": version,
        "build": build,
        "prober_version": prober_ver,
        "issues": issues,
        "warnings": warnings,
    }


def check_security_redlines(root: Path) -> dict[str, Any]:
    issues: list[str] = []

    build_sh = (root / "build.sh").read_text(encoding="utf-8")
    for token in (
        "expectedLocationHelperSHA256",
        "expectedQwenBridgeHelperSHA256",
        "codesign --verify --deep --strict --all-architectures",
    ):
        if token not in build_sh:
            issues.append(f"build.sh missing security invariant: {token}")

    loc_core = (root / "Helper" / "LocationCore.swift").read_text(encoding="utf-8")
    if "/var/db/mac-location-preferences-probe" not in loc_core:
        issues.append("Helper/LocationCore.swift missing MacGPS shared backup path /var/db/mac-location-preferences-probe")

    ai_handoff = (root / "Sources" / "AIHandoff.swift").read_text(encoding="utf-8")
    if "0o600" not in ai_handoff and "0600" not in ai_handoff:
        issues.append("Sources/AIHandoff.swift missing 0600 file permission enforcement")

    plist_kext = (root / "Vendor" / "enableMacosAI" / "com.local.regionkext.plist").read_text(encoding="utf-8")
    if "/Library/Application Support/MacOverseas/" not in plist_kext:
        issues.append("com.local.regionkext.plist must target /Library/Application Support/MacOverseas/")
    if "/usr/local/bin" in plist_kext:
        issues.append("com.local.regionkext.plist must not reference /usr/local/bin")

    return {"ok": len(issues) == 0, "issues": issues}


def check_hygiene(root: Path) -> dict[str, Any]:
    issues: list[str] = []
    todo_hits: list[str] = []
    old_brand_hits: list[str] = []

    scan_dirs = [root / "Sources", root / "Helper", root / "docs"]
    todo_re = re.compile(r"\b(TODO|FIXME|HACK)\b")
    for d in scan_dirs:
        if not d.exists():
            continue
        for fp in sorted(d.rglob("*")):
            if not fp.is_file() or fp.suffix not in {".swift", ".js", ".html", ".css"}:
                continue
            rel = str(fp.relative_to(root))
            for idx, line in enumerate(fp.read_text(encoding="utf-8", errors="ignore").splitlines(), start=1):
                if fp.suffix == ".swift" and todo_re.search(line):
                    todo_hits.append(f"{rel}:{idx}")
                if OLD_BRAND in line:
                    old_brand_hits.append(f"{rel}:{idx}")

    if old_brand_hits:
        issues.append(f"Old brand '{OLD_BRAND}' found in runtime/web files: {old_brand_hits[:10]}")

    return {
        "ok": len(issues) == 0,
        "todo_count": len(todo_hits),
        "todo_hits": todo_hits[:20],
        "old_brand_hits": old_brand_hits[:20],
        "issues": issues,
    }


def check_lessons(root: Path) -> dict[str, Any]:
    path = root / ".agent" / "LESSONS.md"
    if not path.exists():
        return {"ok": False, "error": "Missing .agent/LESSONS.md"}
    text = path.read_text(encoding="utf-8")
    entries: list[dict[str, Any]] = []
    ready_to_promote: list[str] = []

    blocks = re.split(r"(?=^###\s+L-\d+)", text, flags=re.M)
    for blk in blocks:
        m = re.match(r"^###\s+(L-\d+)\s*·\s*(.+)", blk.strip())
        if not m:
            continue
        lid, title = m.group(1), m.group(2).strip()
        status_m = re.search(r"\*\*status\*\*:\s*`([^`]+)`", blk)
        cat_m = re.search(r"\*\*category\*\*:\s*`([^`]+)`", blk)
        occ_m = re.search(r"\*\*occurrences\*\*:\s*`(\[[^\]]*\])`", blk)
        status = status_m.group(1) if status_m else "unknown"
        category = cat_m.group(1) if cat_m else "unknown"
        dates: list[str] = []
        if occ_m:
            dates = sorted(set(re.findall(r"\d{4}-\d{2}-\d{2}", occ_m.group(1))))
        entries.append(
            {
                "id": lid,
                "category": category,
                "status": status,
                "unique_dates": len(dates),
                "dates": dates,
                "title": title,
            }
        )
        if status == "watching" and len(dates) >= 3:
            ready_to_promote.append(lid)

    return {
        "ok": True,
        "total": len(entries),
        "ready_to_promote": ready_to_promote,
        "entries": entries,
    }


def check_local_ops(root: Path, state_dir: Path, prune_worktrees: bool) -> dict[str, Any]:
    # 1. Inspect worktrees & stale loop/* branches
    rc, wt_raw, _ = run_git(root, ["worktree", "list", "--porcelain"])
    worktrees: list[dict[str, Any]] = []
    stale_worktrees: list[dict[str, Any]] = []
    pruned_worktrees: list[str] = []

    if rc == 0:
        cur: dict[str, str] = {}
        for line in wt_raw.splitlines() + [""]:
            if not line.strip():
                if cur.get("worktree"):
                    wt_path = Path(cur["worktree"])
                    branch = cur.get("branch", "").replace("refs/heads/", "")
                    is_main = wt_path.resolve() == root.resolve()
                    info = {"path": str(wt_path), "branch": branch, "is_main": is_main}
                    if not is_main and branch.startswith(("loop/", "t3/")):
                        _, st_out, _ = run_git(wt_path, ["status", "--porcelain"])
                        _, br_out, _ = run_git(root, ["branch", "-vv", "--list", branch])
                        is_clean = st_out == ""
                        upstream_gone = ": gone]" in br_out
                        info["clean"] = is_clean
                        info["upstream_gone"] = upstream_gone
                        if upstream_gone:
                            stale_worktrees.append(info)
                            if prune_worktrees and is_clean:
                                prc, _, _ = run_git(root, ["worktree", "remove", str(wt_path)])
                                if prc == 0:
                                    run_git(root, ["branch", "-D", branch])
                                    pruned_worktrees.append(f"{branch} ({wt_path})")
                    worktrees.append(info)
                cur = {}
            elif " " in line:
                k, v = line.split(" ", 1)
                cur[k] = v

    # 2. Check stale local loop/* branches whose upstream is gone (and not checked out)
    stale_branches: list[str] = []
    pruned_branches: list[str] = []
    rc, bvv, _ = run_git(root, ["branch", "-vv"])
    if rc == 0:
        for line in bvv.splitlines():
            if line.startswith(("*", "+")):
                continue
            parts = line.strip().split()
            if not parts:
                continue
            bname = parts[0]
            if bname.startswith("loop/") and ": gone]" in line:
                stale_branches.append(bname)
                if prune_worktrees:
                    drc, _, _ = run_git(root, ["branch", "-D", bname])
                    if drc == 0:
                        pruned_branches.append(bname)

    # 3. Check local pre-push hook & push.default safety
    _, push_default, _ = run_git(root, ["config", "--show-origin", "--get-all", "push.default"])
    _, common_dir, _ = run_git(root, ["rev-parse", "--git-common-dir"])
    hook_path = (Path(common_dir) if Path(common_dir).is_absolute() else root / common_dir) / "hooks" / "pre-push"
    hook_installed = hook_path.exists() and os.access(hook_path, os.X_OK)

    # 4. Cluster recurring FAQ topics across drafts/github & drafts/x (focus on user question/title, not reply boilerplate)
    topic_counter: Counter[str] = Counter()
    drafts_total = 0
    for sub in ("drafts/github", "drafts/x"):
        d = state_dir / sub
        if not d.exists():
            continue
        for fp in d.glob("*.md"):
            drafts_total += 1
            raw_txt = fp.read_text(encoding="utf-8", errors="ignore")
            parts: list[str] = []
            first_lines = "\n".join(raw_txt.splitlines()[:12])
            parts.append(first_lines)
            for pat in (
                r"##\s*用户原话[^\n]*\n(.*?)(?:\n##\s|\Z)",
                r"\*\*原文内容\*\*[^\n]*\n(.*?)(?:\n-\s*\*\*|\n##\s|\Z)",
            ):
                m = re.search(pat, raw_txt, flags=re.S)
                if m:
                    parts.append(m.group(1))
            sample = "\n".join(parts).lower()
            for topic, kws in FAQ_TOPIC_RULES:
                if any(kw in sample for kw in kws):
                    topic_counter[topic] += 1

    # 5. Check pending X reply queue & dangling sending intents
    q_data = {}
    qpath = state_dir / "x-reply-queue.json"
    if qpath.exists():
        try:
            q_data = json.loads(qpath.read_text(encoding="utf-8"))
        except Exception:
            q_data = {}
    q_items = [x for x in q_data.get("items", []) if isinstance(x, dict)]
    queued_x = sum(1 for x in q_items if x.get("status") == "queued")
    sending_x = sum(1 for x in q_items if x.get("status") == "sending")

    # 6. Determine whether Loop 3 needs heavy LLM work / build.sh today
    _, recent_commits, _ = run_git(root, ["log", "origin/main", "--since=24 hours ago", "--oneline"])
    recent_commit_count = len([l for l in recent_commits.splitlines() if l.strip()])
    cst_now = datetime.now(timezone(timedelta(hours=8)))
    is_sunday_cst = cst_now.weekday() == 6

    return {
        "ok": True,
        "pre_push_hook_installed": hook_installed,
        "push_default_config": push_default or "(clean/empty)",
        "stale_worktrees": stale_worktrees,
        "pruned_worktrees": pruned_worktrees,
        "stale_branches": stale_branches,
        "pruned_branches": pruned_branches,
        "queued_x_replies": queued_x,
        "pending_sending_x_replies": sending_x,
        "recent_commits_24h": recent_commit_count,
        "is_sunday_cst": is_sunday_cst,
        "drafts_analyzed": drafts_total,
        "top_faq_topics": [{"topic": k, "count": v} for k, v in topic_counter.most_common(5)],
    }


def write_loop3_heartbeat(state_dir: Path, ok: bool, detail: dict[str, Any]) -> None:
    hb_path = state_dir / "heartbeat" / "loop3.json"
    hb_path.parent.mkdir(parents=True, exist_ok=True)
    now = datetime.now(timezone.utc)
    payload = {
        "loop": "loop3",
        "event": "audit_repo",
        "ok": ok,
        "timestamp_utc": now.strftime("%Y-%m-%dT%H:%M:%SZ"),
        "timestamp_epoch": now.timestamp(),
        "detail": detail,
    }
    tmp = hb_path.with_suffix(".tmp")
    tmp.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    tmp.replace(hb_path)


def main() -> int:
    default_root = Path(__file__).resolve().parents[2]
    parser = argparse.ArgumentParser(description="Deterministic audit for MacOverseas CI & Loop 3.")
    parser.add_argument("--repo-dir", default=str(default_root))
    parser.add_argument("--state-dir", default=str(DEFAULT_STATE_DIR))
    parser.add_argument("--ci", action="store_true", help="Exit non-zero if any repo/release/security check fails")
    parser.add_argument("--local-ops", action="store_true", help="Include local worktree, hook, queue & FAQ clustering checks")
    parser.add_argument("--prune-worktrees", action="store_true", help="Safely prune clean [gone] loop/* worktrees & branches")
    args = parser.parse_args()

    root = Path(os.path.expanduser(args.repo_dir)).resolve()
    state_dir = Path(os.path.expanduser(args.state_dir)).resolve()

    rules_res = check_rules_ssot(root)
    release_res = check_release_consistency(root)
    sec_res = check_security_redlines(root)
    hygiene_res = check_hygiene(root)
    lessons_res = check_lessons(root)

    all_ok = all(r.get("ok") for r in (rules_res, release_res, sec_res, hygiene_res, lessons_res))
    report: dict[str, Any] = {
        "ok": all_ok,
        "rules_ssot": rules_res,
        "release_consistency": release_res,
        "security_redlines": sec_res,
        "hygiene": hygiene_res,
        "lessons": lessons_res,
    }
    if args.local_ops or args.prune_worktrees:
        local_ops = check_local_ops(root, state_dir, args.prune_worktrees)
        needs_deep = (
            not all_ok
            or len(lessons_res.get("ready_to_promote", [])) > 0
            or local_ops["recent_commits_24h"] > 0
            or local_ops["is_sunday_cst"]
            or local_ops["pending_sending_x_replies"] > 0
            or not local_ops["pre_push_hook_installed"]
        )
        local_ops["loop3_needs_deep_audit"] = needs_deep
        report["local_ops"] = local_ops
        write_loop3_heartbeat(
            state_dir,
            ok=all_ok,
            detail={
                "recent_commits_24h": local_ops["recent_commits_24h"],
                "needs_deep_audit": needs_deep,
                "pruned_worktrees": len(local_ops["pruned_worktrees"]),
            },
        )

    print(json.dumps(report, ensure_ascii=False, indent=2))
    return 0 if (all_ok or not args.ci) else 1


if __name__ == "__main__":
    sys.exit(main())
