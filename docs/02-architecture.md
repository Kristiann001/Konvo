# 02 — Architecture

## Stack

| Layer | Choice | Why |
|-------|--------|-----|
| Mobile | Flutter (Dart) | Single codebase for Android + iOS; good WebRTC/SIP plugin ecosystem |
| API | Django 4.2 LTS + Django REST Framework | Batteries-included ORM/admin; fast to build wallet & billing correctly |
| DB | PostgreSQL 15 | ACID transactions for money; mature, cheap hosting |
| Cache/queue | Redis 7 | OTP codes, rate limits, call-session state, Celery broker |
| Async tasks | Celery + Celery beat | Payment reconciliation, call-record polling, low-balance checks |
| Auth | Custom phone+OTP → JWT (djangorestframework-simplejwt) | Full control; no per-user cost |
| WebRTC/SIP | Flutter `flutter_webrtc` or a SIP plugin (`sip_ua`, `flutter_sip`) | Depends on what the minutes provider requires — see §Calling |
| Payments | M-Pesa Daraja API; Stripe/Flutterwave for cards | See integrations doc |
| SMS/OTP | Africa's Talking or Twilio | Cheapest SMS to Qatar/Kenya numbers |
| Deploy | Docker → Render / Railway / Fly.io; managed Postgres | Simple ops for a small team |

## Components

### Mobile app (`frontend/`)

- **Screens**: splash, phone entry, OTP verify, home (dialer + balance),
  top-up (M-Pesa / card), call screen (active call UI), history, profile,
  settings.
- **Services**: `ApiClient` (Dio/HTTP with JWT interceptor + refresh),
  `AuthService`, `WalletService`, `TelephonyService` (wraps the SIP/WebRTC
  plugin), `PushService` (FCM for payment/call events).
- **State**: Riverpod or Bloc (pick one — Riverpod recommended for simplicity).

### Backend (`backend/`)

Django apps:

- `accounts` — User model (phone as unique ID), OTP challenges, JWT issuance.
- `wallet` — Wallet, immutable LedgerEntry, balance cache.
- `payments` — TopUp requests, M-Pesa STK flow, card checkout sessions,
  webhook/callback handlers, reconciliation.
- `rates` — RateCard (destination prefix → KES/min), provider cost rates.
- `telephony` — Provider abstraction (`TelephonyProvider` interface),
  call sessions, CDR (call detail record) ingestion, balance gating.
- `calls` — Call history exposed to the app (may merge into `telephony`).
- `core` — Shared utils: money type, idempotency helper, permissions.

### Calling architecture — the key decision

The wholesale provider in Qatar will expose **one** of these interfaces;
the backend abstracts all of them behind `TelephonyProvider`:

1. **REST "dial" API** (common for calling-card/termination providers):
   backend calls `POST /calls {from, to, caller_id}` → provider returns a
   SIP/WebRTC session or plays audio to the user. Backend owns billing.
   - *Best case*: user stays in-app, full billing control.
2. **SIP trunk credentials**: app registers directly to provider's SIP
   server with per-user credentials issued by backend. Provider reports
   usage via CDR → backend bills.
   - *Risk*: billing depends on CDR reconciliation; fraud window if
     device misbehaves. Mitigate with short credential TTLs + balance
     pre-auth via SIP `Proxy-Authorization` or periodic re-auth.
3. **PIN/dial-plan access numbers**: user dials an access number + PIN.
   Simplest but worst UX; avoid unless provider forces it.

Whichever is used, **the backend must be able to answer "can this user
afford a call to this destination right now?" synchronously** — so
balance checks live in `telephony.dial()` before delegating to the
provider.

### Payment flows

**M-Pesa STK Push**
```
App → POST /payments/mpesa/stk  {phone}
  → backend creates TopUp(pending) + calls Daraja STK Push
  → user approves on phone
  → Daraja callback → backend verifies → ledger credit → push notify app
  → app polls GET /payments/{id} or receives FCM
```

**Card**
```
App → POST /payments/card/checkout {amount}
  → backend creates PSP session → returns hosted checkout URL / client secret
  → PSP webhook (server-to-server) → ledger credit → notify app
```
Webhooks are the source of truth; client "success" screens are cosmetic.

**OTP**
```
App → POST /auth/otp/request {phone}
  → backend generates 6-digit code, stores hashed in Redis (5-min TTL,
    max 5 attempts), sends via SMS provider
App → POST /auth/otp/verify {phone, code}
  → on success issue JWT pair
```

## Data flow: a call

1. User enters Kenyan number → app calls `GET /rates/quote?to=+2547...`
   → returns `KES/min`, `max_duration_seconds` for current balance.
2. User taps call → `POST /telephony/calls {to}` → backend checks balance,
   creates `CallSession(pending)`, asks provider to initiate.
3. Provider confirms media path → backend marks `active`, starts billing.
4. Call ends → provider CDR/webhook → backend computes duration,
   `ceil(duration / 60) * rate` (pending billing-granularity decision),
   writes ledger debit, closes session.
5. App shows call in history.

## Security notes

- Phone numbers normalized to E.164 at the API boundary.
- OTP codes hashed (never stored plaintext), attempt-limited, rate-limited.
- Daraja callback validated via source-IP allowlist + confirmation checks;
   card webhooks via PSP signature verification.
- Secrets only in environment variables; `.env` gitignored.
- Admin actions (manual credits) require staff user + audited.
