# Konvo — System Design

Konvo is a Flutter mobile application that lets Kenyans living in Qatar make
low-cost calls back home to Kenya. Users top up a prepaid wallet via M-Pesa
(STK Push) or bank card, and are billed per-minute for calls to Kenyan phone
numbers. Konvo buys wholesale minutes from a provider in Qatar (~KSh 1/min)
and resells them at a retail rate (~KSh 4/min).

## Document index

| Doc | Contents |
|-----|----------|
| [01-requirements.md](01-requirements.md) | Product requirements, user stories, MVP scope |
| [02-architecture.md](02-architecture.md) | System architecture, components, data flows |
| [03-database.md](03-database.md) | Data model and schema |
| [04-api.md](04-api.md) | REST API specification |
| [05-integrations.md](05-integrations.md) | M-Pesa, card payments, OTP SMS, telephony provider |
| [06-roadmap.md](06-roadmap.md) | Build phases and milestones |

## High-level architecture

```
┌─────────────┐         HTTPS/REST          ┌──────────────────────────┐
│  Flutter App │ ◄────────────────────────► │   Django REST Backend    │
│  (Android/iOS)│      JWT auth             │                          │
└─────────────┘                            │  ┌────────────────────┐  │
                                           │  │ Auth (phone + OTP) │  │
                                           │  ├────────────────────┤  │
                                           │  │ Wallet / Ledger    │  │
                                           │  ├────────────────────┤  │
                                           │  │ Payments (M-Pesa,  │  │
                                           │  │  card)             │  │
                                           │  ├────────────────────┤  │
                                           │  │ Rates & Billing    │  │
                                           │  ├────────────────────┤  │
                                           │  │ Telephony gateway  │  │
                                           │  └─────────┬──────────┘  │
                                           └────────────┼─────────────┘
                                                        │
                        ┌───────────────┬───────────────┼───────────────┐
                        ▼               ▼               ▼               ▼
                  ┌──────────┐   ┌───────────┐   ┌───────────┐   ┌───────────┐
                  │  M-Pesa  │   │  Card PSP │   │  SMS/OTP │   │ Minutes   │
                  │ Daraja   │   │ (Stripe)  │   │ provider │   │ provider  │
                  └──────────┘   └───────────┘   └───────────┘   │ (Qatar)   │
                                                                 └───────────┘
                                                        │
                                                        ▼
                                                  ┌───────────┐
                                                  │Kenyan PSTN│
                                                  │  numbers  │
                                                  └───────────┘
```

## Repository layout

```
Konvo/
├── docs/                  # This documentation
├── backend/               # Django + DRF API
│   ├── manage.py
│   ├── requirements.txt
│   ├── config/            # Django project settings
│   └── apps/              # accounts, wallet, payments, telephony, calls
└── frontend/                # Flutter app
    ├── pubspec.yaml
    └── lib/
```

## Key business rules

1. **Wallet is the single source of truth for spendable balance.** Every
   balance change goes through an immutable ledger entry — never update the
   balance directly.
2. **Rates are versioned.** A call is billed at the rate snapshot taken when
   the call starts, so mid-call rate changes don't retroactively reprice.
3. **Calls require sufficient balance upfront.** Estimated max duration is
   computed at dial time; calls are capped or warned when balance runs low.
4. **All money is stored in minor units** (cents / fils). KES has 2 decimals.
5. **Provider abstraction.** The Qatar minutes provider is integrated behind
   a `TelephonyProvider` interface so it can be swapped without touching
   billing logic.
6. **Idempotency on payments.** Payment callbacks and STK queries must be
   safe to retry — use provider reference IDs as idempotency keys.
