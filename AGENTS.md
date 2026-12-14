# Agent notes

## Backend

- Django 4.2 + DRF, Python 3.11 venv at `backend/.venv` (pyenv 3.11.8).
- Run: `cd backend && .venv/bin/python manage.py runserver`
- Check: `.venv/bin/python manage.py check` / `makemigrations` / `migrate`
- Settings via `backend/.env` (see `.env.example`). SQLite default; Redis at 127.0.0.1:6379 required for OTP/cache/Celery.
- OTP codes are logged (not SMS'd) while `DEBUG=True` — see `apps/accounts/views.py`.
- Money is integer minor units (KES cents). All balance changes go through `apps/wallet/services.py` (immutable ledger + idempotency keys). Never update `Wallet.balance_minor` directly.
- Telephony providers plug into `apps/telephony/providers/` via the `TelephonyProvider` protocol — no concrete adapter yet (waiting on provider API docs).
- Card payments are stubbed in `apps/payments/card.py` — PSP not chosen yet.

## Mobile

- Flutter app in `frontend/`; SDK not installed on this machine yet.
- `flutter pub get && flutter run` after installing Flutter >= 3.3.
- API base URL in `frontend/lib/config.dart` (default Android emulator loopback).
