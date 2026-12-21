#!/usr/bin/env python3
"""Unified @yushubot X reply guardrail, two-phase outbox idempotency & persistent queue manager (v2.1).

Safety & reliability guarantees:
- Exclusive `fcntl.flock` locking around all history & queue mutations.
- Exact X weighted character count (URLs=23 per t.co wrapping, CJK/emoji/wide=2, ASCII/Latin=1, max 280).
- Conservative new-account warmup defaults: daily cap=6/day, minimum cooldown=45s (recommended random jitter 45-90s).
- Two-phase outbox idempotency: call `begin-send` BEFORE clicking Reply in browser (writes `status: "sending"`),
  then `record` AFTER verifying delivery. If browser/session crashes mid-send, `pending-sends` surfaces dangling
  intents so the next run verifies `@yushubot` replies first instead of blindly double-posting.
- Outbound leak filter blocking local user paths, private state paths, tokens & config names.
"""

from __future__ import annotations

import argparse
import contextlib
import datetime as dt
import fcntl
import json
import os
import random
import re
import sys
import time
from pathlib import Path
from typing import Any, Iterator

DEFAULT_STATE_DIR = Path.home() / ".yushu" / "macoverseas-loop"
DEFAULT_HISTORY_PATH = Path.home() / ".yushu" / "xbot-mail" / "reply-history.jsonl"
DEFAULT_DAILY_LIMIT = 6
DEFAULT_COOLDOWN_SECONDS = 45
QUEUE_EXPIRE_SECONDS = 72 * 3600

URL_RE = re.compile(r"https?://\S+", re.IGNORECASE)
TWEET_ID_RE = re.compile(r"/status/(\d+)")

FORBIDDEN_LEAK_PATTERNS = (
    (re.compile(r"/Users/[A-Za-z0-9._-]+"), "local_mac_user_path"),
    (re.compile(r"~/\.yushu|\.yushu/"), "local_private_state_path"),
    (re.compile(r"\bgh[pousr]_[A-Za-z0-9]{20,}\b"), "github_token"),
    (re.compile(r"\bsk-[A-Za-z0-9_-]{20,}\b"), "api_secret_key"),
    (re.compile(r"smtp_password|notify-config\.json|webhook-config\.json", re.IGNORECASE), "private_config_reference"),
)


def utc_now_iso() -> str:
    return dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


@contextlib.contextmanager
def guard_lock(state_dir: Path) -> Iterator[None]:
    state_dir.mkdir(parents=True, exist_ok=True)
    lock_path = state_dir / ".x-guard.lock"
    with lock_path.open("a+", encoding="utf-8") as lock_f:
        fcntl.flock(lock_f.fileno(), fcntl.LOCK_EX)
        try:
            yield
        finally:
            fcntl.flock(lock_f.fileno(), fcntl.LOCK_UN)


def load_json(path: Path, default: Any) -> Any:
    if not path.exists():
        return default
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except Exception:
        return default


def save_json_secure(path: Path, data: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(path.suffix + ".tmp")
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
        f.write("\n")
    tmp.replace(path)
    os.chmod(path, 0o600)


def extract_tweet_id(value: str) -> str:
    s = (value or "").strip()
    if s.isdigit():
        return s
    m = TWEET_ID_RE.search(s)
    return m.group(1) if m else ""


def x_weighted_length(text: str) -> int:
    """Compute X weighted length: t.co URLs count as 23, CJK/wide/emoji=2, ASCII/Latin=1."""
    total = 0
    pos = 0
    for m in URL_RE.finditer(text):
        segment = text[pos : m.start()]
        total += _weighted_plain(segment)
        total += 23
        pos = m.end()
    total += _weighted_plain(text[pos:])
    return total


def _weighted_plain(segment: str) -> int:
    total = 0
    for ch in segment:
        cp = ord(ch)
        if cp <= 0x10FF or (0x2000 <= cp <= 0x200D) or (0x2010 <= cp <= 0x201F) or (0x2032 <= cp <= 0x2037):
            total += 1
        else:
            total += 2
    return total


def load_history(history_path: Path) -> list[dict[str, Any]]:
    if not history_path.exists():
        return []
    rows: list[dict[str, Any]] = []
    for line in history_path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line:
            continue
        try:
            rows.append(json.loads(line))
        except Exception:
            continue
    return rows


def history_stats(rows: list[dict[str, Any]]) -> dict[str, Any]:
    today = dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%d")
    sent = [r for r in rows if r.get("status") == "sent"]
    today_sent = sum(1 for r in sent if str(r.get("timestamp_utc", "")).startswith(today))
    last_epoch = max((float(r.get("timestamp_epoch") or 0) for r in sent), default=0.0)
    replied_ids = {str(r.get("target_tweet_id")) for r in sent if r.get("target_tweet_id")}
    return {
        "total_sent": len(sent),
        "today_sent": today_sent,
        "last_sent_epoch": last_epoch,
        "replied_tweet_ids": replied_ids,
    }


def load_queue(state_dir: Path) -> dict[str, Any]:
    qpath = state_dir / "x-reply-queue.json"
    data = load_json(qpath, {"items": []})
    if not isinstance(data, dict) or not isinstance(data.get("items"), list):
        data = {"items": []}
    return data


def save_queue(state_dir: Path, data: dict[str, Any]) -> None:
    data["updated_at"] = utc_now_iso()
    save_json_secure(state_dir / "x-reply-queue.json", data)


def check_text_safety(text: str, expected_author: str = "") -> list[str]:
    issues: list[str] = []
    clean = (text or "").strip()
    if not clean:
        issues.append("empty_text")
        return issues
    weighted = x_weighted_length(clean)
    if weighted > 280:
        issues.append(f"over_280_weighted_chars ({weighted}/280)")
    if expected_author:
        handle = f"@{expected_author.lstrip('@').lower()}"
        if handle not in clean.lower():
            issues.append(f"missing_author_mention ({handle})")
    elif "@" not in clean:
        issues.append("missing_any_at_mention")
    for pat, label in FORBIDDEN_LEAK_PATTERNS:
        if pat.search(clean):
            issues.append(f"forbidden_leak:{label}")
    return issues


def _evaluate_check(
    state_dir: Path,
    history_path: Path,
    tweet_id: str,
    author: str,
    text: str,
    daily_limit: int,
    cooldown: int,
) -> dict[str, Any]:
    rows = load_history(history_path)
    stats = history_stats(rows)
    q = load_queue(state_dir)
    sending_ids = {
        str(it.get("target_tweet_id"))
        for it in q["items"]
        if isinstance(it, dict) and it.get("status") == "sending"
    }

    now = time.time()
    cooldown_rem = 0
    if stats["last_sent_epoch"]:
        elapsed = now - stats["last_sent_epoch"]
        if elapsed < cooldown:
            cooldown_rem = max(1, int(cooldown - elapsed))

    blockers: list[str] = []
    if not tweet_id:
        blockers.append("invalid_tweet_id")
    if tweet_id and tweet_id in stats["replied_tweet_ids"]:
        blockers.append("already_replied")
    if tweet_id and tweet_id in sending_ids:
        blockers.append("pending_sending_intent_verify_on_x_first")
    if stats["today_sent"] >= daily_limit:
        blockers.append(f"daily_limit_reached ({stats['today_sent']}/{daily_limit})")
    if cooldown_rem > 0:
        blockers.append(f"cooldown_active ({cooldown_rem}s remaining)")
    blockers.extend(check_text_safety(text, author))

    weighted = x_weighted_length(text)
    return {
        "ok": len(blockers) == 0,
        "allowed": len(blockers) == 0,
        "target_tweet_id": tweet_id,
        "weighted_chars": weighted,
        "raw_chars": len(text),
        "today_sent": stats["today_sent"],
        "daily_limit": daily_limit,
        "cooldown_remaining_seconds": cooldown_rem,
        "recommended_next_jitter_seconds": random.randint(max(45, cooldown), max(90, cooldown + 45)),
        "blockers": blockers,
    }


def cmd_check(args: argparse.Namespace) -> dict[str, Any]:
    state_dir = Path(os.path.expanduser(args.state_dir))
    history_path = Path(os.path.expanduser(args.history_path))
    text = Path(args.text_file).read_text(encoding="utf-8").strip() if args.text_file else (args.text or "").strip()
    tweet_id = extract_tweet_id(args.tweet_id or args.url or "")
    with guard_lock(state_dir):
        return _evaluate_check(state_dir, history_path, tweet_id, args.author or "", text, args.daily_limit, args.cooldown)


def cmd_begin_send(args: argparse.Namespace) -> dict[str, Any]:
    """Phase 1 of two-phase outbox: validate and atomically lock target_tweet_id as status='sending' BEFORE browser click."""
    state_dir = Path(os.path.expanduser(args.state_dir))
    history_path = Path(os.path.expanduser(args.history_path))
    text = Path(args.text_file).read_text(encoding="utf-8").strip() if args.text_file else (args.text or "").strip()
    tweet_id = extract_tweet_id(args.tweet_id or args.url or "")
    with guard_lock(state_dir):
        chk = _evaluate_check(state_dir, history_path, tweet_id, args.author or "", text, args.daily_limit, args.cooldown)
        if not chk["allowed"]:
            return chk
        q = load_queue(state_dir)
        now_iso = utc_now_iso()
        now_epoch = time.time()
        found = False
        for item in q["items"]:
            if str(item.get("target_tweet_id")) == tweet_id:
                item.update(
                    {
                        "status": "sending",
                        "target_author": (args.author or item.get("target_author") or "").lstrip("@"),
                        "target_url": args.url or item.get("target_url") or "",
                        "text": text,
                        "weighted_chars": chk["weighted_chars"],
                        "draft_file": args.draft_file or item.get("draft_file") or "",
                        "sending_started_at": now_iso,
                        "sending_started_epoch": now_epoch,
                        "updated_at": now_iso,
                    }
                )
                found = True
                break
        if not found:
            q["items"].append(
                {
                    "target_tweet_id": tweet_id,
                    "target_author": (args.author or "").lstrip("@"),
                    "target_url": args.url or f"https://x.com/{(args.author or 'i').lstrip('@')}/status/{tweet_id}",
                    "text": text,
                    "weighted_chars": chk["weighted_chars"],
                    "draft_file": args.draft_file or "",
                    "reason": "in_flight_send_intent",
                    "status": "sending",
                    "created_at": now_iso,
                    "created_epoch": now_epoch,
                    "sending_started_at": now_iso,
                    "sending_started_epoch": now_epoch,
                    "updated_at": now_iso,
                }
            )
            q["items"] = q["items"][-200:]
        save_queue(state_dir, q)
        return {**chk, "outbox_status": "sending", "started_at": now_iso}


def cmd_pending_sends(args: argparse.Namespace) -> dict[str, Any]:
    state_dir = Path(os.path.expanduser(args.state_dir))
    history_path = Path(os.path.expanduser(args.history_path))
    with guard_lock(state_dir):
        replied = history_stats(load_history(history_path))["replied_tweet_ids"]
        q = load_queue(state_dir)
        pending = [
            it
            for it in q["items"]
            if isinstance(it, dict) and it.get("status") == "sending" and str(it.get("target_tweet_id") or "") not in replied
        ]
        return {"ok": True, "pending_count": len(pending), "pending_sends": pending}


def cmd_record(args: argparse.Namespace) -> dict[str, Any]:
    """Phase 2 of two-phase outbox: persist final delivery outcome and clear `sending` intent."""
    state_dir = Path(os.path.expanduser(args.state_dir))
    history_path = Path(os.path.expanduser(args.history_path))
    text = Path(args.text_file).read_text(encoding="utf-8").strip() if args.text_file else (args.text or "").strip()
    tweet_id = extract_tweet_id(args.tweet_id or args.url or "")
    if not tweet_id:
        return {"ok": False, "error": "Missing valid --tweet-id or --url"}

    with guard_lock(state_dir):
        record = {
            "timestamp_utc": utc_now_iso(),
            "timestamp_epoch": time.time(),
            "account": args.account.lstrip("@"),
            "channel": args.channel,
            "status": args.status,
            "target_tweet_id": tweet_id,
            "target_author": (args.author or "").lstrip("@"),
            "target_url": args.url or (f"https://x.com/{(args.author or 'i').lstrip('@')}/status/{tweet_id}"),
            "reply_url": args.reply_url or "",
            "draft_file": args.draft_file or "",
            "weighted_chars": x_weighted_length(text),
            "text": text,
        }

        history_path.parent.mkdir(parents=True, exist_ok=True)
        with history_path.open("a", encoding="utf-8") as f:
            f.write(json.dumps(record, ensure_ascii=False) + "\n")
        os.chmod(history_path, 0o600)

        q = load_queue(state_dir)
        updated_queue = False
        for item in q["items"]:
            if str(item.get("target_tweet_id")) == tweet_id:
                item["status"] = "sent" if args.status == "sent" else args.status
                item["reply_url"] = record["reply_url"]
                item["updated_at"] = record["timestamp_utc"]
                updated_queue = True
        if updated_queue:
            save_queue(state_dir, q)

        return {"ok": True, "recorded": record, "queue_updated": updated_queue}


def cmd_queue_add(args: argparse.Namespace) -> dict[str, Any]:
    state_dir = Path(os.path.expanduser(args.state_dir))
    history_path = Path(os.path.expanduser(args.history_path))
    text = Path(args.text_file).read_text(encoding="utf-8").strip() if args.text_file else (args.text or "").strip()
    tweet_id = extract_tweet_id(args.tweet_id or args.url or "")
    if not tweet_id:
        return {"ok": False, "error": "Missing valid --tweet-id or --url"}

    with guard_lock(state_dir):
        stats = history_stats(load_history(history_path))
        if tweet_id in stats["replied_tweet_ids"]:
            return {"ok": True, "skipped": "already_replied", "target_tweet_id": tweet_id}

        safety_issues = check_text_safety(text, args.author or "")
        if safety_issues:
            return {"ok": False, "error": "Text failed safety check", "issues": safety_issues}

        q = load_queue(state_dir)
        now_iso = utc_now_iso()
        now_epoch = time.time()
        for item in q["items"]:
            if str(item.get("target_tweet_id")) == tweet_id:
                if item.get("status") == "sending":
                    return {"ok": False, "error": "pending_sending_intent_verify_on_x_first", "target_tweet_id": tweet_id}
                item.update(
                    {
                        "status": "queued",
                        "target_author": (args.author or item.get("target_author") or "").lstrip("@"),
                        "target_url": args.url or item.get("target_url") or "",
                        "text": text,
                        "weighted_chars": x_weighted_length(text),
                        "draft_file": args.draft_file or item.get("draft_file") or "",
                        "reason": args.reason,
                        "updated_at": now_iso,
                    }
                )
                save_queue(state_dir, q)
                return {"ok": True, "action": "updated", "item": item}

        entry = {
            "target_tweet_id": tweet_id,
            "target_author": (args.author or "").lstrip("@"),
            "target_url": args.url or f"https://x.com/{(args.author or 'i').lstrip('@')}/status/{tweet_id}",
            "text": text,
            "weighted_chars": x_weighted_length(text),
            "draft_file": args.draft_file or "",
            "reason": args.reason,
            "status": "queued",
            "created_at": now_iso,
            "created_epoch": now_epoch,
            "updated_at": now_iso,
        }
        q["items"].append(entry)
        q["items"] = q["items"][-200:]
        save_queue(state_dir, q)
        return {"ok": True, "action": "added", "item": entry}


def cmd_queue_list(args: argparse.Namespace) -> dict[str, Any]:
    state_dir = Path(os.path.expanduser(args.state_dir))
    history_path = Path(os.path.expanduser(args.history_path))
    with guard_lock(state_dir):
        replied = history_stats(load_history(history_path))["replied_tweet_ids"]
        q = load_queue(state_dir)
        now_epoch = time.time()
        changed = False
        due: list[dict[str, Any]] = []
        pending_sending: list[dict[str, Any]] = []
        for item in q["items"]:
            tid = str(item.get("target_tweet_id") or "")
            st = item.get("status")
            if st == "sending":
                if tid in replied:
                    item["status"] = "sent"
                    item["updated_at"] = utc_now_iso()
                    changed = True
                else:
                    pending_sending.append(item)
                continue
            if st == "queued":
                if tid in replied:
                    item["status"] = "sent"
                    item["updated_at"] = utc_now_iso()
                    changed = True
                    continue
                created = float(item.get("created_epoch") or 0)
                if created and (now_epoch - created) > QUEUE_EXPIRE_SECONDS:
                    item["status"] = "expired"
                    item["updated_at"] = utc_now_iso()
                    changed = True
                    continue
                due.append(item)
        if changed:
            save_queue(state_dir, q)
        due.sort(key=lambda x: float(x.get("created_epoch") or 0))
        return {
            "ok": True,
            "due_count": len(due),
            "pending_sending_count": len(pending_sending),
            "total_items": len(q["items"]),
            "pending_sending": pending_sending,
            "due": due,
        }


def cmd_queue_mark(args: argparse.Namespace) -> dict[str, Any]:
    state_dir = Path(os.path.expanduser(args.state_dir))
    tweet_id = extract_tweet_id(args.tweet_id)
    with guard_lock(state_dir):
        q = load_queue(state_dir)
        for item in q["items"]:
            if str(item.get("target_tweet_id")) == tweet_id:
                item["status"] = args.status
                if args.reason:
                    item["reason"] = args.reason
                item["updated_at"] = utc_now_iso()
                save_queue(state_dir, q)
                return {"ok": True, "item": item}
        return {"ok": False, "error": f"Tweet {tweet_id} not found in queue"}


def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(description="Unified @yushubot X reply guardrail, outbox & persistent queue manager.")
    p.add_argument("--state-dir", default=str(DEFAULT_STATE_DIR))
    p.add_argument("--history-path", default=str(DEFAULT_HISTORY_PATH))
    sub = p.add_subparsers(dest="cmd", required=True)

    for name, help_text in (
        ("check", "Read-only validation of reply text, weighted chars, dedupe, daily cap & cooldown"),
        ("begin-send", "Phase 1 outbox: validate AND atomically mark status=sending BEFORE clicking Reply"),
    ):
        pc = sub.add_parser(name, help=help_text)
        pc.add_argument("--tweet-id", default="")
        pc.add_argument("--url", default="")
        pc.add_argument("--author", default="")
        pc.add_argument("--draft-file", default="")
        pc.add_argument("--text", default="")
        pc.add_argument("--text-file", default="")
        pc.add_argument("--daily-limit", type=int, default=DEFAULT_DAILY_LIMIT)
        pc.add_argument("--cooldown", type=int, default=DEFAULT_COOLDOWN_SECONDS)

    sub.add_parser("pending-sends", help="List unresolved status=sending intents requiring X verification before retry")

    pr = sub.add_parser("record", help="Phase 2 outbox: record sent/failed @yushubot reply and clear sending intent")
    pr.add_argument("--tweet-id", default="")
    pr.add_argument("--url", default="")
    pr.add_argument("--author", default="")
    pr.add_argument("--reply-url", default="")
    pr.add_argument("--draft-file", default="")
    pr.add_argument("--text", default="")
    pr.add_argument("--text-file", default="")
    pr.add_argument("--account", default="yushubot")
    pr.add_argument("--channel", default="t3-preview-browser")
    pr.add_argument("--status", default="sent", choices=["sent", "failed", "blocked_captcha"])

    pqa = sub.add_parser("queue-add", help="Queue a vetted reply that was throttled or blocked by captcha")
    pqa.add_argument("--tweet-id", default="")
    pqa.add_argument("--url", default="")
    pqa.add_argument("--author", default="")
    pqa.add_argument("--draft-file", default="")
    pqa.add_argument("--text", default="")
    pqa.add_argument("--text-file", default="")
    pqa.add_argument("--reason", default="throttled_per_run_limit")

    sub.add_parser("queue-list", help="List due queued replies and dangling sending intents")

    pqm = sub.add_parser("queue-mark", help="Update a queued/sending reply status")
    pqm.add_argument("--tweet-id", required=True)
    pqm.add_argument(
        "--status",
        required=True,
        choices=["queued", "sending", "sent", "skipped", "expired", "blocked_captcha"],
    )
    pqm.add_argument("--reason", default="")

    return p


def main() -> int:
    args = build_parser().parse_args()
    handlers = {
        "check": cmd_check,
        "begin-send": cmd_begin_send,
        "pending-sends": cmd_pending_sends,
        "record": cmd_record,
        "queue-add": cmd_queue_add,
        "queue-list": cmd_queue_list,
        "queue-mark": cmd_queue_mark,
    }
    res = handlers[args.cmd](args)
    print(json.dumps(res, ensure_ascii=False, indent=2))
    return 0 if res.get("ok") else 1


if __name__ == "__main__":
    sys.exit(main())
