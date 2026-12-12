# 05 — External Integrations

## 1. M-Pesa (Safaricom Daraja API)

**What we need from Safaricom**: a Paybill or Till number + Daraja API
credentials (Consumer Key/Secret). Apply via the Safaricom Developer Portal
— approval can take days; start early.

**Flow — STK Push (Lipa na M-Pesa Online)**:
1. `POST /oauth/v1/generate?grant_type=client_credentials` → access token
   (cache ~1h in Redis).
2. `POST /mpesa/stkpush/v1/processrequest` with
   `BusinessShortCode` (Paybill), `PartyA` (customer MSISDN 2547...),
   `AccountReference`, `TransactionDesc`, `Amount`, `CallBackURL`,
   `Password` (base64 of shortcode+passkey+timestamp).
3. User gets STK prompt → approves → Daraja POSTs result to our callback.
4. On `ResultCode == 0` → credit wallet (idempotent on
   `CheckoutRequestID`/`MpesaReceiptNumber`).

**Python lib**: `mpesa` (daraja SDK) or raw `requests` — raw is fine, the
API is small.

**Callback security**: restrict callback endpoint by IP allowlist; verify
amount matches the pending TopUp; never trust client-side success.

**Edge cases**: user ignores prompt → TopUp expires (poll
`/mpesa/stkpushquery/v1/query` after ~60s, mark `expired`); double
callback → idempotency key on `provider_ref`.

## 2. Card payments

**Recommendation**: start with **Flutterwave** or **Paystack** — both have
strong Africa coverage, support cards issued in Qatar/Kenya, and simple
hosted checkout. Stripe is an alternative but Qatar card acceptance and
available features should be verified first.

**Flow**:
1. Backend creates a payment link / checkout session for `amount_minor`.
2. User completes 3DS on hosted page.
3. PSP sends signed webhook → backend verifies signature → credits wallet.

**PCI**: use hosted checkout / tokenized fields — card data never touches
our servers.

## 3. SMS / OTP

Options for sending OTP to +974 (Qatar) numbers:

| Provider | Notes |
|----------|-------|
| **Africa's Talking** | Cheapest for Africa; SMS to international may route via partners — verify Qatar delivery & cost |
| **Twilio** | Reliable globally, ~$0.05/SMS to Qatar; Verify API has built-in OTP + fraud protection |
| **WhatsApp OTP** | Cheapest per-message in many markets; needs WhatsApp Business API approval |
| **Firebase Phone Auth** | Free tier generous; adds Google dependency; reCAPTCHA on Android |

**Design**: `OTPService` interface with pluggable backend. OTP = 6 digits,
SHA-256 hashed in Redis, 5-min TTL, max 5 verify attempts, resend cooldown
60s. Consider WhatsApp OTP later for cost.

## 4. Wholesale minutes provider (Qatar)

This is the least-defined piece — **get the provider's API docs before
finalizing `telephony`**. Questions to ask them:

1. Do you offer a **REST API** to initiate calls, a **SIP trunk**, or
   **dial-in access numbers + PIN**?
2. How are calls authenticated and rated? Per-second or per-minute billing?
3. How do we receive **CDRs/usage records** (polling API, webhook, CSV, SIP
   CDR)? Format and latency?
4. What caller ID / CLI can we present? (Some providers require whitelisting.)
5. Fraud controls: can you cap spend, require balance pre-auth, or support
   per-call max duration?
6. Settlement: prepaid credit, postpaid invoicing, minimum commitment?

**Interface to implement** (in `apps/telephony/providers/base.py`):

```python
class TelephonyProvider(Protocol):
    def check_balance(self) -> Decimal: ...
    def initiate_call(self, to_e164: str, max_seconds: int) -> ProviderCall: ...
    def fetch_cdr(self, provider_call_id: str) -> CDR | None: ...
    def estimate_cost(self, destination: str, seconds: int) -> Decimal: ...
```

CDR ingestion runs via Celery beat (poll every 1–5 min) until provider
confirms the call ended; billing writes the ledger debit.

## 5. Push notifications

**Firebase Cloud Messaging (FCM)** — free, works for both platforms.
Used for: payment success/failure, low-balance warning, missed call.
Requires `google-services.json` / `GoogleService-Info.plist` in the app.

## Environment variables (backend)

```
SECRET_KEY=
DATABASE_URL=postgres://...
REDIS_URL=redis://...
MPESA_CONSUMER_KEY=        MPESA_CONSUMER_SECRET=
MPESA_PASSKEY=             MPESA_SHORTCODE=        MPESA_CALLBACK_URL=
CARD_PSP_SECRET_KEY=       CARD_PSP_WEBHOOK_SECRET=
OTP_PROVIDER_API_KEY=
TELEPHONY_PROVIDER_KIND=   TELEPHONY_PROVIDER_API_KEY=  TELEPHONY_PROVIDER_API_SECRET=
JWT_SIGNING_KEY=
FCM_SERVER_KEY=
```
