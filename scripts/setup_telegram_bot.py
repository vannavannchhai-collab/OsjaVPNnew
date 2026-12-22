#!/usr/bin/env python3
"""Register the Telegram Bot webhook for the OsjaVPN Telegram Gate Worker.

Usage:
  python3 scripts/setup_telegram_bot.py \
    --bot-token 123456:ABCDEF... \
    --worker-url https://osjavpn-telegram-gate.your-subdomain.workers.dev \
    --webhook-secret YOUR_WEBHOOK_SECRET

Pure Python standard library (no pip install needed).
"""
import argparse
import json
import urllib.request


def call_api(bot_token: str, method: str, payload: dict) -> dict:
    url = f"https://api.telegram.org/bot{bot_token}/{method}"
    data = json.dumps(payload).encode("utf-8")
    req = urllib.request.Request(
        url, data=data, headers={"Content-Type": "application/json"}, method="POST"
    )
    with urllib.request.urlopen(req, timeout=20) as resp:
        body = json.loads(resp.read().decode("utf-8"))
    if not body.get("ok"):
        raise SystemExit(f"Telegram API error on {method}: {body}")
    return body["result"]


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--bot-token", required=True, help="Bot token from @BotFather")
    p.add_argument("--worker-url", required=True, help="https://...workers.dev")
    p.add_argument("--webhook-secret", required=True, help="Must match WEBHOOK_SECRET secret")
    args = p.parse_args()

    base = args.worker_url.rstrip("/")
    if not base.startswith("https://"):
        raise SystemExit("Worker URL must start with https://")

    me = call_api(args.bot_token, "getMe", {})
    print(f"Connected to bot: @{me.get('username')} (id={me.get('id')})")

    call_api(
        args.bot_token,
        "setMyCommands",
        {
            "commands": [{"command": "start", "description": "ផ្ទៀងផ្ទាត់ភាពជាសមាជិក OsjaVPN"}]
        },
    )

    result = call_api(
        args.bot_token,
        "setWebhook",
        {
            "url": f"{base}/webhook/telegram",
            "secret_token": args.webhook_secret,
            "allowed_updates": ["message", "chat_member"],
            "drop_pending_updates": False,
        },
    )
    print("setWebhook result:", result)

    info = call_api(args.bot_token, "getWebhookInfo", {})
    print("Webhook info:", json.dumps({k: info.get(k) for k in ("url", "allowed_updates", "last_error_message") if info.get(k) is not None}, ensure_ascii=False, indent=2))
    print("\nDone! Remember: add this bot as an ADMIN in your Telegram group.")


if __name__ == "__main__":
    main()
