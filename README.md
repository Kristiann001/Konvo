# Konvo

Low-cost calls to Kenya for Kenyans in Qatar. Flutter app + Django REST
backend. Users top up a prepaid wallet via M-Pesa (STK Push) or card and pay
per-minute for calls to Kenyan numbers, resold from a wholesale minutes
provider.

**Start with the design docs:** [`docs/README.md`](docs/README.md)

## Repo layout

- `docs/` — system design (requirements, architecture, DB, API, integrations, roadmap)
- `backend/` — Django 4.2 + DRF API (apps: accounts, wallet, payments, rates, telephony)
- `mobile/` — Flutter app (needs Flutter SDK >= 3.3; not yet scaffolded with `flutter create`)

## Quick start (backend)

```bash
cd backend
python3.11 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env          # then fill in values
python manage.py migrate
python manage.py runserver
# OTP codes are logged in DEBUG mode; Redis must be running for OTP/cache.
```

API docs: see `docs/04-api.md`. Admin panel: `/admin/`.

## Status

- [x] Design docs
- [x] Backend scaffold: auth (phone+OTP→JWT), wallet+ledger, rates, M-Pesa STK, telephony abstraction
- [ ] Card PSP integration (pending provider choice)
- [ ] Concrete telephony provider adapter (pending provider API docs)
- [ ] SMS/OTP provider wiring (currently DEBUG-logs codes)
- [ ] Flutter SDK install + `flutter create`/`pub get`
- [ ] FCM push notifications
