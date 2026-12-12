# 04 — API Specification

Base URL: `https://api.konvo.app/v1` · Auth: `Authorization: Bearer <jwt>`
All money fields are integer minor units (KES cents) unless suffixed `_kes`.
Errors: `{ "error": { "code": "...", "message": "..." } }`

## Auth

### POST /auth/otp/request
Request OTP for a phone number.
```json
{ "phone": "+97450000000" }
```
→ `202 { "expires_in": 300 }` (generic response — don't leak whether the
number is registered; auto-register on first verify)
Rate limit: 3 req / 10 min per phone, 10 / hour per IP.

### POST /auth/otp/verify
```json
{ "phone": "+97450000000", "code": "483920" }
```
→ `200 { "access": "...", "refresh": "...", "user": {...} }`
→ `400 otp_invalid` / `429 otp_too_many_attempts` / `410 otp_expired`

### POST /auth/refresh — rotate refresh token.
### POST /auth/logout — blacklist refresh token.

## Profile

### GET /me → `{ id, phone, name, email, balance_minor }`
### PATCH /me — update name/email.

## Wallet

### GET /wallet → `{ balance_minor, currency }`
### GET /wallet/transactions?type=&page= — paginated ledger history.

## Rates

### GET /rates/quote?to=%2B2547XXXXXXXX
→ `{ to, destination, rate_minor_per_min, currency,
     max_duration_seconds, min_balance_minor }`
`max_duration_seconds` = floor(balance / rate) * 60 — the app shows this
before dialing.

## Payments / Top-ups

### POST /payments/mpesa/stk
```json
{ "amount_minor": 5000, "phone": "+254712345678" }
```
→ `202 { "topup_id", "status": "pending" }`

### GET /payments/{id} → status poll (`pending|completed|failed`).

### POST /payments/card/checkout
```json
{ "amount_minor": 5000 }
```
→ `{ "checkout_url" | "client_secret", "topup_id" }`

### POST /payments/webhooks/{provider}
Server-to-server callbacks (Daraja callback, Stripe/Flutterwave webhook).
Not JWT-authed — verified by signature/IP. Always return 200 fast,
process async.

## Telephony / Calls

### POST /telephony/calls
```json
{ "to": "+254712345678" }
```
→ `201 { "call_id", "provider_session", "expires_at" }` — backend has
already validated balance ≥ 1 min and locked the rate snapshot.
Errors: `402 insufficient_balance`, `422 invalid_destination`,
`503 provider_unavailable`.

### GET /telephony/calls — call history (paginated).
### GET /telephony/calls/{id} — detail incl. duration & amount billed.
### POST /telephony/calls/{id}/end — client-initiated hangup (belt & braces;
provider CDR is authoritative).

## Conventions

- Pagination: `?page=&page_size=` (max 50) → `{ results, count, next, prev }`.
- Idempotency: `Idempotency-Key` header supported on POST endpoints that
  move money or create calls.
- All timestamps ISO-8601 UTC.
- Rate limiting via Redis (django-ratelimit / DRF throttles).
