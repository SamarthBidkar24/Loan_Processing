# OTP relay

This laptop-side Python script polls `HLQ.OTP.OUTBOX` with the Zowe CLI,
sends complete OTP requests to Telegram, and deletes a member only after
Telegram confirms delivery. It does not run on z/OS.

## Requirements

- Python 3 on the laptop
- Zowe CLI installed and signed in to the correct z/OSMF profile
- Access to list, read, and delete members in the OTP outbox data set
- A Telegram bot token and the destination chat ID

## Configure

1. Copy `tools/.env.example` to `tools/.env`.
2. Set `HLQ` to your high-level qualifier.
3. Set `TELEGRAM_BOT_TOKEN` and `TELEGRAM_CHAT_ID`.
4. Optionally set `POLL_SECONDS`; it defaults to 3 seconds.
5. Keep `tools/.env` private. It is excluded by `.gitignore`.

## Run

From the project root in PowerShell:

```powershell
python tools/otp_relay.py
```

By default, startup deletes existing outbox members without sending them.
Use `--keep-existing` to process those members normally:

```powershell
python tools/otp_relay.py --keep-existing
```

Use `--dry-run` to display masked preview messages without sending or deleting:

```powershell
python tools/otp_relay.py --dry-run --keep-existing
```

Press Ctrl+C to stop the polling loop. Logs mask the mobile number and never
print the OTP, Telegram token, or request URL.
