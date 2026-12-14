# Konvo

Low-cost calls to Kenya for Kenyans in Qatar. Flutter app + Django REST
backend. Users top up a prepaid wallet via **M-Pesa (STK Push)** or **card**,
and pay per-minute for calls to Kenyan numbers (+254), resold from a
wholesale minutes provider in Qatar.

**📐 Design docs:** [`docs/README.md`](docs/README.md) — start there.
Diagrams: [`docs/07-diagrams.md`](docs/07-diagrams.md).

---

## Repository layout

```
Konvo/
├── docs/                  # System design documentation
│   ├── 01-requirements.md
│   ├── 02-architecture.md
│   ├── 03-database.md
│   ├── 04-api.md
│   ├── 05-integrations.md
│   ├── 06-roadmap.md
│   └── 07-diagrams.md     # Mermaid diagrams of the whole system
├── backend/               # Django 4.2 + DRF API
│   ├── manage.py
│   ├── requirements.txt
│   ├── .env.example       # ← copy to .env and fill in
│   ├── config/            # project settings, urls, celery
│   └── apps/
│       ├── accounts/      # phone + OTP auth, JWT
│       ├── wallet/        # balance + immutable ledger
│       ├── payments/      # M-Pesa STK, card checkout, webhooks
│       ├── rates/         # per-minute rates (prefix matching)
│       └── telephony/     # provider abstraction, calls, CDR billing
└── frontend/                # Flutter app (Android/iOS/Web/Linux)
    └── lib/
        ├── main.dart      # router + app entry
        ├── providers.dart # shared Riverpod providers
        ├── config.dart    # API base URL
        ├── screens/
        │   ├── auth/      # phone entry, OTP verify
        │   ├── home/      # HomeShell + Keypad/Recents/Wallet/Profile tabs
        │   ├── calls/     # active call screen
        │   └── wallet/    # M-Pesa & card top-up screens
        └── services/      # api_client, auth, wallet, payments, telephony, contacts
```

---

## Prerequisites (install once)

| Tool | Version | Install |
|------|---------|---------|
| Python | 3.11+ | `pyenv install 3.11.8` (already on this machine) |
| Redis | 7.x | `sudo apt install redis-server` (already running) |
| Flutter | stable ≥3.3 | ✅ installed via snap (`/snap/bin/flutter`) |
| Android Studio | latest | **needed for Android builds** — https://developer.android.com/studio |
| PostgreSQL | 15+ | optional for dev (SQLite works); required for production |

---

## Backend setup

```bash
cd backend

# 1. Create venv & install deps (Python 3.11)
~/.pyenv/versions/3.11.8/bin/python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt

# 2. Configure environment
cp .env.example .env       # then edit .env (see "Credentials you need" below)

# 3. Create DB tables & create admin user
python manage.py migrate
python manage.py createsuperuser   # for /admin/ panel

# 4. Seed a starter rate so quotes work
python manage.py shell
>>> from apps.rates.models import RateCard
>>> RateCard.objects.create(destination_prefix="254", retail_rate_minor=400, label="Kenya")
>>> RateCard.objects.create(destination_prefix="2547", retail_rate_minor=350, label="Kenya mobile")

# 5. Run
python manage.py runserver          # API on http://127.0.0.1:8000
celery -A config worker -l info     # background jobs (separate terminal)
celery -A config beat -l info       # scheduled jobs (separate terminal)
```

- Admin panel: http://127.0.0.1:8000/admin/
- API base: `http://127.0.0.1:8000/api/v1/` (see `docs/04-api.md`)
- **OTP codes are printed in the runserver log while `DEBUG=True`** (SMS not wired yet).

---

## Mobile app setup

```bash
cd frontend
flutter pub get
flutter run                     # pick a device (chrome/linux/web-server for now)
```

**API base URL** is set in `lib/config.dart`. Defaults:

| Running on | Use |
|------------|-----|
| Android emulator | `http://10.0.2.2:8000/api/v1` (default) ✅ |
| Physical device | your PC's LAN IP, e.g. `http://192.168.1.5:8000/api/v1` |
| iOS simulator | `http://localhost:8000/api/v1` |
| Web preview | `--dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1` |

Web preview (what's running now):

```bash
cd backend && .venv/bin/python manage.py runserver   # terminal 1
cd frontend && flutter run -d web-server --web-port=8080 \
    --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1   # terminal 2
# open http://127.0.0.1:8080
```

**Contacts tab** only works on a real Android/iOS device (needs contacts
permission — handled automatically by `flutter_contacts`).

---

## Credentials & accounts YOU need to obtain

These are the external dependencies. **Start the slow ones first** — approvals take days.

### 1. Safaricom Daraja (M-Pesa) — REQUIRED for top-ups
- Apply: https://developer.safaricom.co.live / `.co.ke` developer portal
- You need a **Paybill or Buy Goods (Till)** number + API credentials
- Then set in `backend/.env`:
  ```
  MPESA_CONSUMER_KEY=...
  MPESA_CONSUMER_SECRET=...
  MPESA_PASSKEY=...
  MPESA_SHORTCODE=...          # your Paybill/Till number
  MPESA_ENV=sandbox            # switch to production when live
  MPESA_CALLBACK_URL=https://your-domain/api/v1/payments/webhooks/mpesa/
  ```
- Sandbox works for development before approval.

### 2. Minutes provider (Qatar) — REQUIRED for calls
- Get their **API documentation** and ask:
  - REST dial API, SIP trunk, or access-number + PIN?
  - How are CDRs/usage records delivered (API poll, webhook, CSV)?
  - Per-second or per-minute billing? Fraud/spend caps?
- Plug into `backend/apps/telephony/providers/` — see `docs/05-integrations.md` §4.
- Until then, call initiation returns `provider_not_configured` by design.

### 3. SMS/OTP provider — REQUIRED before launch (dev works without)
- Options: Africa's Talking (cheapest), Twilio Verify, WhatsApp OTP
- Set `OTP_PROVIDER_API_KEY` in `.env` and wire into `apps/accounts/views.py`
  (currently codes are logged to console in DEBUG mode).

### 4. Card payments PSP — REQUIRED for card top-ups
- Choose: **Flutterwave** or **Paystack** (Africa-friendly) or Stripe
- Implement `apps/payments/card.py` (`create_checkout` + `verify_webhook_signature`)
- Set `CARD_PSP_SECRET_KEY` + `CARD_PSP_WEBHOOK_SECRET`.

### 5. Firebase — for push notifications (FCM)
- Create a Firebase project → add Android/iOS apps → download
  `google-services.json` / `GoogleService-Info.plist` into `frontend/`
- Set `FCM_SERVER_KEY` in backend `.env`.

### 6. Store accounts (when ready to publish)
- Google Play Console: $25 one-time
- Apple Developer Program: $99/year
- A domain name for `MPESA_CALLBACK_URL` / webhooks (needs public HTTPS —
  use ngrok for local dev: `ngrok http 8000`)

---

## Environment variables cheat sheet

All in `backend/.env` (copy from `.env.example`):

| Variable | Needed for | Priority |
|----------|-----------|----------|
| `SECRET_KEY`, `DEBUG`, `ALLOWED_HOSTS` | everything | ✅ set already |
| `DATABASE_URL` | Postgres in prod | dev: sqlite OK |
| `REDIS_URL` | OTP, cache, Celery | ✅ local redis |
| `MPESA_*` | M-Pesa top-ups | 🔴 get credentials |
| `OTP_PROVIDER_API_KEY` | real SMS OTP | 🟡 dev logs codes |
| `CARD_PSP_*` | card top-ups | 🔴 choose PSP first |
| `TELEPHONY_PROVIDER_*` | calls | 🔴 get provider docs |
| `FCM_SERVER_KEY` | push notifications | 🟡 |
| `SENTRY_DSN` | error monitoring | ⚪ optional |

---

## How money flows (the 3 rules that matter)

1. **Wallet balance is never edited directly** — every change is an
   immutable `LedgerEntry` with an idempotency key (safe against double
   callbacks/retries).
2. **Rates are snapshotted at call start** — price changes never reprice
   an in-progress call.
3. **Calls are billed from provider CDRs**, per started minute
   (`ceil(seconds/60) × rate`). Provider webhook/poll → Celery → ledger debit.

---

## Current status

- [x] System design docs + diagrams
- [x] Backend: OTP auth, wallet ledger, M-Pesa STK flow, rate engine,
      telephony abstraction, Celery jobs — **tested end-to-end**
- [x] Flutter app: login → 4-tab shell (Keypad+Contacts / Recents /
      Wallet / Profile), top-up screens, call screen
- [ ] Android SDK install (for on-device testing + Play Store)
- [ ] SMS provider wiring (OTP currently logged in dev)
- [ ] Card PSP implementation
- [ ] Concrete telephony provider adapter (blocked on provider docs)
- [ ] FCM push notifications
- [ ] Production deploy (Postgres, Redis, HTTPS domain, env secrets)

## Useful commands

```bash
# backend checks
cd backend && .venv/bin/python manage.py check
.venv/bin/python manage.py makemigrations && .venv/bin/python manage.py migrate

# frontend
cd frontend && flutter analyze && flutter pub get
flutter run -d chrome          # quick UI check
```
