#!/usr/bin/env python3
"""Notification dispatcher for MacOverseas Loops (Email SMTP / Feishu Webhook / Feishu MCP / Local Queue).

Reads local private config from ~/.yushu/macoverseas-loop/notify-config.json (0600, never committed).
Supports:
- mode="smtp": direct email via SMTP SSL/STARTTLS (default smtp.feishu.cn:465 for Feishu Mail)
- mode="webhook": direct Feishu custom bot webhook (optional HMAC-SHA256 secret signing)
- mode="feishu_mcp": outputs structured im_v1_message_create parameters for the calling Agent
- mode="unconfigured": appends notification cleanly to pending-notifications.md without failing
"""

from __future__ import annotations

import argparse
import base64
import hashlib
import hmac
import html
import json
import os
import re
import smtplib
import ssl
import sys
import time
import urllib.error
import urllib.request
from datetime import datetime, timezone
from email.message import EmailMessage
from email.utils import formataddr, formatdate
from pathlib import Path
from typing import Any

DEFAULT_STATE_DIR = Path.home() / ".yushu" / "macoverseas-loop"

LEVEL_META = {
    "info": ("blue", "ℹ️", "#2563EB"),
    "action_required": ("orange", "🔔", "#EA580C"),
    "high_risk": ("red", "🚨", "#DC2626"),
    "warning": ("yellow", "⚠️", "#D97706"),
}

LINK_RE = re.compile(r"\[([^\]]+)\]\((https?://[^)\s]+)\)")
BARE_URL_RE = re.compile(r"(?<!['\"=])(https?://[^\s<>)]+)")
INLINE_CODE_RE = re.compile(r"`([^`]+)`")
BOLD_RE = re.compile(r"\*\*([^*]+)\*\*")


def utc_now_iso() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def load_config(state_dir: Path) -> dict[str, Any]:
    cfg_path = state_dir / "notify-config.json"
    if not cfg_path.exists():
        return {"mode": "unconfigured"}
    try:
        return json.loads(cfg_path.read_text(encoding="utf-8"))
    except Exception:
        return {"mode": "unconfigured"}


def format_inline_md(text: str) -> str:
    escaped = html.escape(text)
    escaped = LINK_RE.sub(r'<a href="\2" style="color:#2563EB;text-decoration:none;">\1</a>', escaped)
    escaped = INLINE_CODE_RE.sub(
        r'<code style="background:#F3F4F6;padding:1px 5px;border-radius:4px;font-family:ui-monospace,SFMono-Regular,Menlo,monospace;font-size:13px;">\1</code>',
        escaped,
    )
    escaped = BOLD_RE.sub(r"<strong>\1</strong>", escaped)
    # Linkify bare URLs not already inside href="..."
    parts = re.split(r"(<a\b[^>]*>.*?</a>)", escaped)
    for i, part in enumerate(parts):
        if not part.startswith("<a "):
            parts[i] = BARE_URL_RE.sub(r'<a href="\1" style="color:#2563EB;text-decoration:none;">\1</a>', part)
    return "".join(parts)


def markdown_to_html(md: str) -> str:
    lines = md.strip().splitlines()
    out: list[str] = []
    in_list = False
    in_code = False
    code_buf: list[str] = []

    def close_list() -> None:
        nonlocal in_list
        if in_list:
            out.append("</ul>")
            in_list = False

    for line in lines:
        stripped = line.strip()
        if stripped.startswith("```"):
            close_list()
            if not in_code:
                in_code = True
                code_buf = []
            else:
                out.append(
                    '<pre style="background:#0F172A;color:#E2E8F0;padding:12px 14px;border-radius:8px;'
                    'overflow-x:auto;font-family:ui-monospace,SFMono-Regular,Menlo,monospace;font-size:12.5px;line-height:1.5;">'
                    + html.escape("\n".join(code_buf))
                    + "</pre>"
                )
                in_code = False
                code_buf = []
            continue

        if in_code:
            code_buf.append(line)
            continue

        if not stripped:
            close_list()
            continue

        if stripped.startswith("### "):
            close_list()
            out.append(f'<h3 style="margin:16px 0 8px;font-size:15px;color:#111827;">{format_inline_md(stripped[4:])}</h3>')
        elif stripped.startswith("## "):
            close_list()
            out.append(f'<h2 style="margin:18px 0 8px;font-size:16px;color:#111827;">{format_inline_md(stripped[3:])}</h2>')
        elif stripped.startswith("# "):
            close_list()
            out.append(f'<h1 style="margin:18px 0 10px;font-size:18px;color:#111827;">{format_inline_md(stripped[2:])}</h1>')
        elif stripped.startswith("> "):
            close_list()
            out.append(
                f'<blockquote style="margin:10px 0;padding:8px 12px;border-left:3px solid #D1D5DB;'
                f'background:#F9FAFB;color:#374151;">{format_inline_md(stripped[2:])}</blockquote>'
            )
        elif re.match(r"^[-*]\s+", stripped):
            if not in_list:
                out.append('<ul style="margin:8px 0 12px;padding-left:20px;line-height:1.65;">')
                in_list = True
            item_text = re.sub(r"^[-*]\s+", "", stripped)
            out.append(f'<li style="margin:4px 0;">{format_inline_md(item_text)}</li>')
        elif stripped == "---":
            close_list()
            out.append('<hr style="border:none;border-top:1px solid #E5E7EB;margin:14px 0;" />')
        else:
            close_list()
            out.append(f'<p style="margin:8px 0;line-height:1.65;">{format_inline_md(stripped)}</p>')

    close_list()
    if in_code and code_buf:
        out.append(
            '<pre style="background:#0F172A;color:#E2E8F0;padding:12px 14px;border-radius:8px;overflow-x:auto;">'
            + html.escape("\n".join(code_buf))
            + "</pre>"
        )
    return "\n".join(out)


def send_smtp_email(cfg: dict[str, Any], title: str, body: str, level: str, loop_name: str) -> tuple[bool, str]:
    host = (cfg.get("smtp_host") or "smtp.feishu.cn").strip()
    port = int(cfg.get("smtp_port") or 465)
    security = (cfg.get("smtp_security") or "ssl").strip().lower()
    sender_email = (cfg.get("sender_email") or "").strip()
    sender_name = (cfg.get("sender_name") or "Mac解锁助手 Loop").strip()
    password = (cfg.get("smtp_password") or "").strip()
    raw_recipients = cfg.get("recipient_email") or ""

    if isinstance(raw_recipients, list):
        recipients = [str(r).strip() for r in raw_recipients if str(r).strip()]
    else:
        recipients = [r.strip() for r in re.split(r"[,;\s]+", str(raw_recipients)) if r.strip()]

    if not sender_email or not password or not recipients:
        return False, "Incomplete SMTP config (requires sender_email, smtp_password, recipient_email)."

    _, icon, accent = LEVEL_META.get(level, ("blue", "ℹ️", "#2563EB"))
    subject = f"[MacOverseas · {loop_name}] {icon} {title}"

    plain_text = (
        f"{title}\n"
        f"{'=' * 48}\n\n"
        f"{body.strip()}\n\n"
        f"--\n"
        f"Mac解锁助手（MacOverseas）分级半自动维护 Loop · {utc_now_iso()}\n"
        f"说明：用户疑问已按授权即时回复并归档；代码修改（Draft PR）、PR 合并与公开发版仍等待你审批。\n"
    )

    body_html = markdown_to_html(body)
    full_html = f"""<!doctype html>
<html lang="zh-CN">
<body style="margin:0;padding:24px;background:#F3F4F6;font-family:-apple-system,BlinkMacSystemFont,'SF Pro Text','PingFang SC','Helvetica Neue',sans-serif;color:#1F2937;font-size:14px;">
  <div style="max-width:680px;margin:0 auto;background:#FFFFFF;border-radius:14px;overflow:hidden;border:1px solid #E5E7EB;">
    <div style="background:{accent};color:#FFFFFF;padding:16px 22px;">
      <div style="font-size:12px;opacity:0.9;letter-spacing:0.4px;">MacOverseas · {html.escape(loop_name)}</div>
      <div style="font-size:17px;font-weight:600;margin-top:4px;">{icon} {html.escape(title)}</div>
    </div>
    <div style="padding:20px 22px;">
      {body_html}
    </div>
    <div style="padding:12px 22px;background:#F9FAFB;border-top:1px solid #E5E7EB;font-size:12px;color:#6B7280;">
      Mac解锁助手（MacOverseas）分级半自动维护 Loop · {utc_now_iso()} · 疑问直回，代码/PR/发版等你确认
    </div>
  </div>
</body>
</html>"""

    msg = EmailMessage()
    msg["Subject"] = subject
    msg["From"] = formataddr((sender_name, sender_email))
    msg["To"] = ", ".join(recipients)
    msg["Date"] = formatdate(localtime=True)
    msg.set_content(plain_text)
    msg.add_alternative(full_html, subtype="html")

    context = ssl.create_default_context()
    try:
        if security == "ssl":
            with smtplib.SMTP_SSL(host, port, timeout=20, context=context) as server:
                server.login(sender_email, password)
                server.send_message(msg, from_addr=sender_email, to_addrs=recipients)
        else:
            with smtplib.SMTP(host, port, timeout=20) as server:
                server.ehlo()
                server.starttls(context=context)
                server.ehlo()
                server.login(sender_email, password)
                server.send_message(msg, from_addr=sender_email, to_addrs=recipients)
        return True, f"sent via {host}:{port} ({security}) from {sender_email} to {', '.join(recipients)}"
    except smtplib.SMTPAuthenticationError as exc:
        return False, f"SMTP authentication failed ({exc.smtp_code}): check Feishu Mail third-party dedicated password"
    except Exception as exc:
        return False, f"SMTP error ({type(exc).__name__}): {exc}"


def build_card(title: str, body: str, level: str, loop_name: str) -> dict[str, Any]:
    template, icon, _ = LEVEL_META.get(level, ("blue", "ℹ️", "#2563EB"))
    header_title = f"{icon} [{loop_name}] {title}"
    return {
        "config": {"wide_screen_mode": True},
        "header": {
            "template": template,
            "title": {"tag": "plain_text", "content": header_title},
        },
        "elements": [
            {"tag": "markdown", "content": body.strip()},
            {
                "tag": "note",
                "elements": [
                    {
                        "tag": "plain_text",
                        "content": f"MacOverseas 分级半自动维护 Loop · {utc_now_iso()} · 疑问直回，代码/PR/发版等你确认",
                    }
                ],
            },
        ],
    }


def gen_webhook_sign(timestamp: str, secret: str) -> str:
    string_to_sign = f"{timestamp}\n{secret}"
    hmac_code = hmac.new(string_to_sign.encode("utf-8"), digestmod=hashlib.sha256).digest()
    return base64.b64encode(hmac_code).decode("utf-8")


def send_webhook(webhook_url: str, secret: str, card: dict[str, Any]) -> tuple[bool, str]:
    payload: dict[str, Any] = {"msg_type": "interactive", "card": card}
    if secret:
        ts = str(int(time.time()))
        payload["timestamp"] = ts
        payload["sign"] = gen_webhook_sign(ts, secret)
    data = json.dumps(payload, ensure_ascii=False).encode("utf-8")
    req = urllib.request.Request(
        webhook_url,
        data=data,
        headers={"Content-Type": "application/json; charset=utf-8"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=15) as resp:
            resp_text = resp.read().decode("utf-8", errors="ignore")
            parsed = json.loads(resp_text) if resp_text else {}
            code = parsed.get("code", parsed.get("StatusCode", 0))
            if code != 0:
                return False, f"Feishu webhook returned code={code}: {resp_text[:300]}"
            return True, resp_text[:300]
    except urllib.error.URLError as exc:
        return False, f"HTTP error: {exc}"
    except Exception as exc:
        return False, str(exc)


def append_local_queue(state_dir: Path, title: str, body: str, level: str, loop_name: str, reason: str) -> Path:
    queue_path = state_dir / "pending-notifications.md"
    queue_path.parent.mkdir(parents=True, exist_ok=True)
    entry = (
        f"\n---\n\n"
        f"## [{utc_now_iso()}] [{loop_name}] ({level}) {title}\n\n"
        f"> 本地队列原因：{reason}\n\n"
        f"{body.strip()}\n"
    )
    with queue_path.open("a", encoding="utf-8") as f:
        f.write(entry)
    return queue_path


def main() -> int:
    parser = argparse.ArgumentParser(description="Send or queue notifications (Email SMTP / Feishu) for MacOverseas Loops.")
    parser.add_argument("--title", default="MacOverseas Loop 通知", help="Notification title")
    parser.add_argument("--body", default="", help="Markdown notification body")
    parser.add_argument("--body-file", default="", help="Read notification body from file")
    parser.add_argument("--level", choices=list(LEVEL_META.keys()), default="action_required")
    parser.add_argument("--loop", default="MacOverseas", help="Loop tag, e.g. Loop1/Loop2/Loop3")
    parser.add_argument("--state-dir", default=str(DEFAULT_STATE_DIR))
    parser.add_argument("--test", action="store_true", help="Send a connectivity test message")
    args = parser.parse_args()

    state_dir = Path(os.path.expanduser(args.state_dir))
    state_dir.mkdir(parents=True, exist_ok=True)

    if args.test:
        title = "飞书邮箱通知连通性测试"
        body = (
            "你好！**Mac解锁助手（MacOverseas）** 自动化维护 Loop 邮件推送已正式连通。\n\n"
            "- **Loop 1（每 30 分钟）**：巡检 GitHub Issues / PR 与本地人工投喂箱\n"
            "- **Loop 2（每 2 小时）**：两级轻筛 X（Twitter）反馈与主帖回复\n"
            "- **Loop 3（每日北京时间 03:00）**：代码去屎山、安全红线审计与三振升规\n\n"
            "> 当前为分级半自动模式：明确用户疑问可按红线即时回复；代码改动仅提 Draft PR、绝不自动合入或公开发版。"
        )
        level = "info"
    else:
        title = args.title
        body = Path(args.body_file).read_text(encoding="utf-8") if args.body_file else args.body
        level = args.level

    if not body.strip():
        print(json.dumps({"ok": False, "error": "Notification body is empty."}, ensure_ascii=False))
        return 1

    cfg = load_config(state_dir)
    mode = (cfg.get("mode") or "unconfigured").strip().lower()

    if mode == "smtp":
        ok, detail = send_smtp_email(cfg, title, body, level, args.loop)
        if ok:
            print(json.dumps({"ok": True, "status": "sent_smtp", "detail": detail}, ensure_ascii=False))
            return 0
        qpath = append_local_queue(state_dir, title, body, level, args.loop, f"smtp failed: {detail}")
        print(
            json.dumps(
                {
                    "ok": False,
                    "status": "smtp_failed_queued_locally",
                    "error": detail,
                    "queue_path": str(qpath),
                },
                ensure_ascii=False,
            )
        )
        return 1 if args.test else 0

    card = build_card(title, body, level, args.loop)

    if mode == "webhook" and cfg.get("webhook_url"):
        ok, detail = send_webhook(cfg["webhook_url"], cfg.get("webhook_secret", ""), card)
        if ok:
            print(json.dumps({"ok": True, "status": "sent_webhook", "detail": detail}, ensure_ascii=False))
            return 0
        qpath = append_local_queue(state_dir, title, body, level, args.loop, f"webhook failed: {detail}")
        print(
            json.dumps(
                {
                    "ok": False,
                    "status": "webhook_failed_queued_locally",
                    "error": detail,
                    "queue_path": str(qpath),
                },
                ensure_ascii=False,
            )
        )
        return 1 if args.test else 0

    if mode == "feishu_mcp" and cfg.get("receive_id") and cfg.get("receive_id_type"):
        print(
            json.dumps(
                {
                    "ok": True,
                    "status": "dispatch_via_feishu_mcp",
                    "mcp_tool": "im_v1_message_create",
                    "mcp_arguments": {
                        "params": {"receive_id_type": cfg["receive_id_type"]},
                        "data": {
                            "receive_id": cfg["receive_id"],
                            "msg_type": "interactive",
                            "content": json.dumps(card, ensure_ascii=False),
                        },
                    },
                },
                ensure_ascii=False,
                indent=2,
            )
        )
        return 0

    qpath = append_local_queue(
        state_dir,
        title,
        body,
        level,
        args.loop,
        "notify-config.json 尚未配置 smtp / webhook / feishu_mcp",
    )
    print(
        json.dumps(
            {
                "ok": True,
                "status": "queued_locally",
                "queue_path": str(qpath),
                "hint": f"Configure {state_dir / 'notify-config.json'} to enable live notification.",
            },
            ensure_ascii=False,
        )
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
