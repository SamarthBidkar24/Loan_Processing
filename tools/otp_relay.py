"""Relay OTP outbox records to Telegram using the Zowe CLI."""

import argparse
import json
import re
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path
from urllib.error import URLError
from urllib.parse import urlencode
from urllib.request import Request, urlopen


ROOT = Path(__file__).resolve().parent
CONFIG = ROOT / ".env"
FAILED_POLLS = {}
GAVE_UP = set()


def load_config():
    """Read simple KEY=VALUE settings without printing their values."""
    values = {}
    if CONFIG.exists():
        for raw_line in CONFIG.read_text(encoding="utf-8").splitlines():
            line = raw_line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            key, value = line.split("=", 1)
            values[key.strip()] = value.strip().strip("\"'")
    return {
        "HLQ": values.get("HLQ", "").strip(),
        "TELEGRAM_BOT_TOKEN": values.get("TELEGRAM_BOT_TOKEN", ""),
        "TELEGRAM_CHAT_ID": values.get("TELEGRAM_CHAT_ID", ""),
        "POLL_SECONDS": values.get("POLL_SECONDS", "3"),
    }


def log(member, mobile, status):
    """Print only the time, member, masked mobile, and status."""
    stamp = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    masked = "***" + mobile[-4:] if len(mobile) >= 4 else "***"
    print(f"{stamp} {member} {masked} {status}", flush=True)


def zowe(args):
    """Run one Zowe command without exposing output on failures."""
    command = subprocess.list2cmdline(["zowe.cmd"] + args)
    try:
        result = subprocess.run(
            command,
            shell=True,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=60,
        )
    except Exception:
        return 1, ""
    return result.returncode, result.stdout


def member_names(value):
    """Find member names in common Zowe JSON response shapes."""
    found = []
    if isinstance(value, dict):
        for key, item in value.items():
            if key.lower() in ("member", "membername", "name"):
                if isinstance(item, str) and re.fullmatch(
                        r"[A-Za-z0-9@$#]{1,8}", item):
                    found.append(item.upper())
            found.extend(member_names(item))
    elif isinstance(value, list):
        for item in value:
            found.extend(member_names(item))
    return found


def parse_member_lines(output):
    """Read member names from the CLI's plain text listing."""
    names = []
    for raw_line in output.splitlines():
        candidate = raw_line.strip().strip("\"'")
        if re.fullmatch(r"[A-Za-z0-9@$#]{1,8}", candidate):
            names.append(candidate.upper())
    return names


def list_members(dataset):
    """List members with JSON first and plain text as a fallback."""
    code, output = zowe([
        "files", "list", "all-members", dataset, "--rfj"
    ])
    if code == 0:
        try:
            data = json.loads(output)
            names = member_names(data)
            if names:
                return sorted(set(names)), True
        except (ValueError, TypeError):
            pass
    code, output = zowe(["files", "list", "all-members", dataset])
    if code != 0:
        print(f"Zowe list failed with exit code {code}", flush=True)
        return [], False
    return sorted(set(parse_member_lines(output))), True


def delete_member(dataset, member):
    """Delete one outbox member and report only its command status."""
    code, _ = zowe([
        "files", "delete", "data-set", f"{dataset}({member})",
        "--for-sure",
    ])
    return code == 0, code


def send_message(mobile, text, config):
    """Send one message to the configured Telegram chat."""
    token = config["TELEGRAM_BOT_TOKEN"]
    endpoint = "https://api.telegram.org/bot" + token + "/sendMessage"
    body = urlencode({
        "chat_id": config["TELEGRAM_CHAT_ID"],
        "text": text,
    }).encode("utf-8")
    request = Request(endpoint, data=body, method="POST")
    try:
        with urlopen(request, timeout=20) as response:
            result = json.loads(response.read().decode("utf-8"))
            return response.status == 200 and result.get("ok") is True
    except (URLError, TimeoutError, ValueError, OSError):
        return False


def read_record(dataset, member):
    """Read one member and return its text only on a successful command."""
    code, output = zowe([
        "files", "view", "data-set", f"{dataset}({member})"
    ])
    if code != 0:
        print(f"Zowe read failed with exit code {code}", flush=True)
        return None
    return output.rstrip("\r\n")


def process_member(dataset, member, config, dry_run):
    """Validate, relay, and then delete one complete record."""
    if member in GAVE_UP:
        return
    record = read_record(dataset, member)
    if record is None:
        return
    if len(record) < 38:
        log(member, "", "incomplete record; retry next poll")
        return

    mobile = record[8:18]
    otp = record[18:24]
    if not re.fullmatch(r"[0-9]{10}", mobile) or not re.fullmatch(
            r"[0-9]{6}", otp):
        log(member, mobile, "invalid record")
        if not dry_run:
            deleted, code = delete_member(dataset, member)
            if not deleted:
                print(f"Zowe delete failed with exit code {code}", flush=True)
        return

    message = (
        f"Loan OTP for mobile ending {mobile[-4:]}: {otp}. "
        "Valid 5 minutes. Do not share."
    )
    if dry_run:
        log(member, mobile, "would send: " + message.replace(otp, "******"))
        return

    success = False
    for attempt in range(3):
        if send_message(mobile, message, config):
            success = True
            break
        if attempt < 2:
            time.sleep(2)

    if not success:
        FAILED_POLLS[member] = FAILED_POLLS.get(member, 0) + 1
        log(member, mobile, "FAILED")
        if FAILED_POLLS[member] >= 3:
            GAVE_UP.add(member)
            log(member, mobile, "gave up after 3 failed polls")
        return

    deleted, code = delete_member(dataset, member)
    if deleted:
        FAILED_POLLS.pop(member, None)
        log(member, mobile, "sent and deleted")
    else:
        print(f"Zowe delete failed with exit code {code}", flush=True)
        log(member, mobile, "sent; delete failed")


def purge_existing(dataset):
    """Delete old requests without sending them."""
    members, ok = list_members(dataset)
    if not ok:
        return
    purged = 0
    for member in members:
        deleted, code = delete_member(dataset, member)
        if deleted:
            purged += 1
        else:
            print(f"Zowe delete failed with exit code {code}", flush=True)
    log("-", "", f"purged {purged} old requests")


def main():
    """Load settings and run the outbox polling loop."""
    parser = argparse.ArgumentParser(description="Relay loan OTP requests")
    parser.add_argument("--keep-existing", action="store_true")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    config = load_config()

    if not config["HLQ"]:
        print("Configuration error: HLQ is missing from tools/.env")
        return 2
    try:
        poll_seconds = max(1, int(config["POLL_SECONDS"]))
    except ValueError:
        print("Configuration error: POLL_SECONDS must be an integer")
        return 2
    if not args.dry_run and (
            not config["TELEGRAM_BOT_TOKEN"] or
            not config["TELEGRAM_CHAT_ID"]):
        print("Configuration error: Telegram settings are missing")
        return 2

    dataset = config["HLQ"] + ".OTP.OUTBOX"
    if not args.keep_existing and not args.dry_run:
        purge_existing(dataset)

    try:
        while True:
            members, ok = list_members(dataset)
            if ok:
                for member in members:
                    process_member(dataset, member, config, args.dry_run)
            time.sleep(poll_seconds)
    except KeyboardInterrupt:
        log("-", "", "relay stopped")
    return 0


if __name__ == "__main__":
    sys.exit(main())
