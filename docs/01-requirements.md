# 01 — Requirements

## Product summary

Konvo lets Kenyans in Qatar call Kenyan phone numbers at low per-minute
rates. Users maintain a prepaid wallet topped up via M-Pesa or card, and pay
per minute used. Konvo sources minutes wholesale from a Qatar-based provider
and resells at a markup.

## Actors

- **User (caller)** — Kenyan national / resident in Qatar with a smartphone.
- **Admin** — Konvo operator managing rates, providers, transactions,
  user support (Django admin).
- **External systems** — M-Pesa Daraja, card PSP, SMS/OTP provider,
  wholesale minutes provider, Kenyan PSTN.

## Functional requirements

### Accounts & auth
- Register with phone number (E.164, e.g. `+974...` for Qatar).
- Login via OTP sent by SMS (or missed-call/flash-call fallback later).
- JWT-based session tokens for the mobile app.
- Profile: name, phone, avatar (optional), emergency contact (optional).

### Wallet
- View current balance (KES).
- Transaction history: top-ups, call charges, refunds, adjustments.
- Minimum top-up amount (e.g. KES 50); maximum configurable.

### Top-ups
- **M-Pesa STK Push**: user enters M-Pesa phone → Daraja STK push →
  user approves on handset → callback credits wallet.
- **Card**: hosted card checkout / card tokenization via PSP →
  webhook credits wallet.
- Receipts for every successful top-up.

### Calling
- Dial a Kenyan phone number (validated E.164 / +254 format).
- Per-minute rate displayed before the call; rate depends on destination
  (Kenya mobile vs fixed line may differ later).
- Real-time balance deduction per elapsed minute (or post-call billing
  with a minimum-charge floor — see open questions).
- Call history with date, destination, duration, amount charged.
- In-call UI: timer, balance remaining, end-call, mute/speaker.
- Low-balance warning at configurable threshold (e.g. 2 minutes left).

### Rates & billing (admin)
- Configurable retail rate per destination (KES/min).
- Configurable wholesale cost rate per provider (for margin reporting).
- Rate changes apply to new calls only (snapshot at call start).

### Admin
- User management (view, suspend, credit/debit adjustments).
- Transaction & call log inspection.
- Provider management (credentials, health, cost rates).
- Reporting: revenue, margin, minutes sold, top-up totals.

## Non-functional requirements

- **Latency**: call setup should feel instant; billing webhooks must be
  processed within seconds.
- **Reliability**: payment callbacks may arrive out of order or be
  retried — all handlers must be idempotent.
- **Security**: TLS everywhere, secrets in env vars, JWT expiry + refresh,
  rate-limit auth endpoints, PCI scope minimized by using hosted card fields.
- **Availability**: stateless API so it can scale horizontally; PostgreSQL
  as system of record; Redis for OTP codes, rate limits, call sessions.
- **Compliance**: collect only necessary data; M-Pesa goes through Safaricom
  Daraja (requires a Paybill/Till + API credentials); card payments via a
  licensed PSP.

## MVP scope (v1)

- Phone + OTP auth
- Wallet + ledger
- M-Pesa STK Push top-up
- Card top-up (Stripe or Flutterwave — see integrations doc)
- Outbound calls to Kenyan numbers via the minutes provider
- Call history + transaction history
- Admin panel for rates/users/transactions

## Out of scope for v1 (future)

- Incoming calls, call recording, voicemail
- Contacts sync, caller ID spoofing/local presence numbers
- Multi-currency wallets (QAR/USD top-up)
- Referral/agent commission system
- Web dashboard for users

## Open questions

1. **Billing granularity**: bill per started minute (telco convention) or
   per-second? Affects margin math and provider reconciliation.
2. **Provider interface**: does the Qatar minutes provider expose a REST
   API, SIP trunk credentials, or a dial-plan? This determines whether
   calls are "API-initiated" or SIP REGISTER-based from the device.
3. **OTP delivery**: SMS to +974 numbers — which aggregator is cheapest
   (Africa's Talking, Twilio, WhatsApp OTP)?
4. **Card PSP**: Stripe may not support Qatar-issued cards well —
   Flutterwave/Paystack/HyperPay are alternatives. Confirm target.
5. **Minimum balance to dial**: e.g. must hold ≥ 1 minute of credit.
6. **Regulatory**: does reselling international calls to Kenya require any
   Qatar/UAE licensing or Safaricom partner agreement? Confirm with provider.
