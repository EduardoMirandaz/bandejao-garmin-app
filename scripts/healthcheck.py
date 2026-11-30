#!/usr/bin/env python3
"""Daily health check for the USP restaurant API used by the watch app.

Validates that the static hash still works and that responses keep the shape
the watch app parses. On failure, posts an alert to a Discord webhook
(env DISCORD_WEBHOOK_URL) and exits non-zero.
"""
import json
import os
import sys
import urllib.parse
import urllib.request

BASE = "https://uspdigital.usp.br/rucard/servicos"
HASH = os.environ.get("USP_HASH", "596df9effde6f877717b4e81fdb2ca9f")
RESTAURANT_ID = os.environ.get("RESTAURANT_ID", "6")  # Central (Butantã)


def post(path: str) -> object:
    body = urllib.parse.urlencode({"hash": HASH}).encode()
    req = urllib.request.Request(BASE + path, data=body, method="POST")
    with urllib.request.urlopen(req, timeout=30) as resp:
        raw = resp.read()
    try:
        return json.loads(raw)
    except json.JSONDecodeError:
        raise RuntimeError(f"{path}: non-JSON response (hash rotated?): {raw[:120]!r}")


def check() -> list[str]:
    problems = []
    try:
        campuses = post("/restaurants")
        ids = [r["id"] for c in campuses for r in c["restaurants"]]
        if not ids:
            problems.append("/restaurants returned no restaurants")
    except Exception as e:  # noqa: BLE001 - report anything
        problems.append(f"/restaurants failed: {e}")

    try:
        menu = post(f"/menu/{RESTAURANT_ID}")
        if menu["message"]["error"]:
            problems.append(f"/menu error flag: {menu['message']['message']}")
        for meal in menu["meals"]:
            meal["date"], meal["lunch"]["menu"], meal["dinner"]["menu"]
    except Exception as e:  # noqa: BLE001
        problems.append(f"/menu/{RESTAURANT_ID} failed: {e}")
    return problems


def notify(problems: list[str]) -> None:
    url = os.environ.get("DISCORD_WEBHOOK_URL")
    if not url:
        return
    content = "🚨 **Bandejão Garmin – USP API health check failed**\n" + "\n".join(
        f"• {p}" for p in problems
    )
    req = urllib.request.Request(
        url,
        data=json.dumps({"content": content[:1900]}).encode(),
        headers={"Content-Type": "application/json", "User-Agent": "bandejao-healthcheck"},
        method="POST",
    )
    urllib.request.urlopen(req, timeout=30)


if __name__ == "__main__":
    issues = check()
    if issues:
        print("\n".join(issues), file=sys.stderr)
        notify(issues)
        sys.exit(1)
    print("USP API OK")
