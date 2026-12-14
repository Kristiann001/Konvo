# 07 — System Diagrams

Render these in any Mermaid-capable viewer (GitHub, VS Code Markdown Preview,
mermaid.live).

## 1. High-level architecture

```mermaid
flowchart LR
    subgraph Client["Flutter App (Android/iOS)"]
        UI["Screens: Keypad · Recents · Wallet · Profile · Call"]
        SVC["Services: API client · Auth · Wallet · Payments · Telephony"]
        UI --- SVC
    end

    subgraph Backend["Django REST API"]
        AUTH["accounts<br/>phone + OTP → JWT"]
        WALLET["wallet<br/>immutable ledger"]
        PAY["payments<br/>M-Pesa STK · card"]
        RATES["rates<br/>prefix → KES/min"]
        TEL["telephony<br/>provider abstraction · CDR billing"]
        ADMIN["Django Admin<br/>users · rates · txns"]
    end

    DB[(PostgreSQL)]
    RD[(Redis<br/>OTP · cache · rate limits)]
    CELERY["Celery workers + beat<br/>(CDR polling · top-up expiry)"]

    SVC -- "HTTPS + JWT" --> AUTH
    SVC --> WALLET
    SVC --> PAY
    SVC --> RATES
    SVC --> TEL
    AUTH & WALLET & PAY & RATES & TEL --> DB
    AUTH & WALLET --> RD
    TEL --> CELERY
    PAY --> CELERY

    subgraph External["External services"]
        SAF["Safaricom Daraja<br/>(M-Pesa STK)"]
        PSP["Card PSP<br/>(Flutterwave/Paystack/Stripe)"]
        SMS["SMS/OTP provider"]
        PROV["Qatar minutes provider<br/>(REST / SIP / access no.)"]
        PSTN["Kenyan phone network (+254)"]
        FCM["Firebase Cloud Messaging"]
    end

    PAY --> SAF
    PAY --> PSP
    AUTH --> SMS
    TEL --> PROV
    PROV --> PSTN
    Backend -.-> FCM
```

## 2. Login / OTP flow

```mermaid
sequenceDiagram
    actor U as User
    participant A as Flutter App
    participant B as Backend
    participant R as Redis
    participant S as SMS provider

    U->>A: Enter phone (+974...)
    A->>B: POST /auth/otp/request {phone}
    B->>B: Normalize to E.164
    B->>R: Store OTP (hashed, 5-min TTL)
    B->>S: Send SMS code
    B-->>A: 202 expires_in=300
    U->>A: Enter 6-digit code
    A->>B: POST /auth/otp/verify {phone, code}
    B->>R: Check code + attempts (max 5)
    alt valid
        B->>B: Get-or-create user, mark verified
        B-->>A: access + refresh JWT
        A->>A: Store tokens → home (Keypad tab)
    else invalid/expired
        B-->>A: 400/410 error → retry
    end
```

## 3. Top-up flows

```mermaid
flowchart TD
    subgraph M-Pesa["M-Pesa STK Push"]
        M1["App: POST /payments/mpesa/stk<br/>(amount + phone)"] --> M2["Backend: create TopUp(pending)<br/>call Daraja STK Push"]
        M2 --> M3["User approves on handset"]
        M3 --> M4["Daraja callback → verify<br/>ResultCode=0"]
        M4 --> M5["Ledger credit (idempotent)<br/>TopUp → completed"]
        M5 --> M6["FCM notify app → balance updates"]
        M2 -.->|callback lost| M7["Celery: stkpushquery fallback<br/>expire after 10 min"]
    end

    subgraph Card["Card payment"]
        C1["App: POST /payments/card/checkout"] --> C2["Backend → PSP hosted checkout"]
        C2 --> C3["User pays (3DS) on hosted page"]
        C3 --> C4["PSP webhook (signed) → verify"]
        C4 --> C5["Ledger credit → completed"]
    end
```

## 4. Call flow (billing-critical path)

```mermaid
sequenceDiagram
    actor U as User
    participant A as Flutter App
    participant B as Backend
    participant W as Wallet/Ledger
    participant P as Minutes provider
    participant K as Kenyan PSTN

    U->>A: Dial +2547...
    A->>B: GET /rates/quote?to=+2547...
    B-->>A: rate KES/min + max_duration (from balance)
    U->>A: Tap Call
    A->>B: POST /telephony/calls/initiate
    B->>B: Validate balance ≥ min, lock rate snapshot
    B->>P: initiate_call(to, max_seconds)
    P-->>B: provider_call_id + session_info
    B-->>A: call session (WebRTC/SIP params)
    A->>P: Establish media path
    P->>K: Bridge call to Kenyan number
    Note over P,K: Call in progress
    P-->>B: CDR (duration, answered)
    B->>W: Debit ceil(minutes) × rate (idempotent)
    B-->>A: Call ends → history shows billed amount
```

## 5. Data model

```mermaid
erDiagram
    USER ||--o| WALLET : has
    USER ||--o{ TOPUP : makes
    USER ||--o{ CALL_SESSION : places
    USER ||--o{ LEDGER_ENTRY : via_wallet
    WALLET ||--o{ LEDGER_ENTRY : contains
    PROVIDER ||--o{ CALL_SESSION : carries
    PROVIDER ||--o{ PROVIDER_COST_RATE : priced_at
    RATE_CARD }o--|| "prefix" : matches
    TOPUP }o--|| LEDGER_ENTRY : credits
    CALL_SESSION }o--|| LEDGER_ENTRY : debits

    USER {
        uuid id
        string phone UK "E.164"
        string name
        bool is_phone_verified
    }
    WALLET {
        uuid id
        bigint balance_minor "cached"
        string currency
    }
    LEDGER_ENTRY {
        uuid id
        enum entry_type "topup|call_charge|refund|adjustment"
        bigint amount_minor "+/-"
        bigint balance_after_minor
        string idempotency_key UK
    }
    TOPUP {
        uuid id
        enum method "mpesa|card"
        bigint amount_minor
        enum status "pending|completed|failed|expired"
        string provider_ref
    }
    RATE_CARD {
        string destination_prefix
        int retail_rate_minor "per min"
        bool is_active
    }
    PROVIDER {
        string name
        enum kind "rest_dial|sip_trunk|access_number"
        jsonb credentials
    }
    CALL_SESSION {
        uuid id
        string to_number
        enum status "initiated|active|ended|failed"
        int rate_snapshot_minor
        int duration_seconds
        bigint billed_minor
    }
```

## 6. Screen map (Flutter)

```mermaid
flowchart TD
    LOGIN["Login<br/>phone → OTP → verified"] --> SHELL["Home shell (bottom nav)"]
    SHELL --> KEYPAD["Keypad tab<br/>dial pad · rate quote · contacts"]
    SHELL --> RECENTS["Recents tab<br/>call history"]
    SHELL --> WALLET["Wallet tab<br/>balance · top-up · transactions"]
    SHELL --> PROFILE["Profile tab<br/>account · help · logout"]
    KEYPAD -->|tap Call| CALL["Active call screen<br/>timer · end call"]
    KEYPAD -->|Contacts tab| CONTACTS["Device contacts<br/>(normalized +254)"]
    CONTACTS --> CALL
    WALLET --> TOPUP_M["Top up — M-Pesa<br/>STK push + status poll"]
    WALLET --> TOPUP_C["Top up — card<br/>hosted checkout"]
    TOPUP_M --> WALLET
    TOPUP_C --> WALLET
```
