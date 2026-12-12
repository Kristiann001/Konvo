# 06 — Roadmap

## Phase 0 — Provider & account legwork (do in parallel with dev)
- [ ] Get minutes provider API docs / SIP details; confirm interface type
- [ ] Safaricom Daraja API application (Paybill/Till + credentials)
- [ ] Decide OTP provider; buy SMS credits
- [ ] Decide card PSP (Flutterwave vs Paystack vs Stripe)
- [ ] Register Apple Developer ($99/yr) + Google Play ($25) accounts
- [ ] Domain + VPS/cloud account

## Phase 1 — Backend core (auth, wallet, ledger)
- [ ] Django project + DRF, Postgres, Redis, Celery
- [ ] `accounts`: phone+OTP, JWT
- [ ] `wallet`: Wallet, LedgerEntry, atomic balance ops
- [ ] `rates`: RateCard with prefix matching
- [ ] Admin panel: users, rates, manual adjustments
- [ ] Tests: ledger immutability, OTP expiry/attempts

## Phase 2 — Money in
- [ ] M-Pesa STK Push + callback + query fallback
- [ ] Card checkout + webhook
- [ ] TopUp status polling, receipts, FCM notifications
- [ ] Reconciliation job (payments vs ledger)

## Phase 3 — Calling
- [ ] Implement chosen `TelephonyProvider` against real provider
- [ ] `telephony`: call initiation, balance gating, rate snapshot
- [ ] CDR ingestion → billing job
- [ ] Call history APIs
- [ ] Low-balance enforcement + warnings

## Phase 4 — Flutter app
- [ ] Project setup (Riverpod, Dio, go_router)
- [ ] Auth flow screens (phone → OTP)
- [ ] Home/dialer with live rate quote
- [ ] Top-up screens (M-Pesa STK, card webview)
- [ ] Call screen (WebRTC/SIP plugin + timer + balance)
- [ ] History, profile, settings
- [ ] FCM push handling

## Phase 5 — Launch prep
- [ ] Load testing billing path (concurrent top-ups/calls)
- [ ] Fraud rules: velocity limits, new-account caps, blocklist
- [ ] Play Store + App Store listings, privacy policy
- [ ] Monitoring: Sentry, uptime checks, provider health alerts
- [ ] Runbook: stuck TopUps, provider outage, balance disputes

## Estimated critical path
Provider docs → telephony integration is the biggest unknown. Everything
else is standard. Get Phase 0 answers before deep telephony work.
