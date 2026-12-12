# 03 — Database Schema

PostgreSQL. All money in **integer minor units** (KES cents) — never floats.
All tables have `created_at` / `updated_at` unless noted.

## accounts

### User
Django auth user extended.

| field | type | notes |
|-------|------|-------|
| id | uuid pk | |
| phone | varchar(20) unique | E.164, e.g. `+97450000000` |
| name | varchar(120) | |
| email | varchar(255) null | optional |
| is_active | bool | suspend flag |
| date_joined | datetime | |

### OtpChallenge
| field | type | notes |
|-------|------|-------|
| id | uuid pk | |
| phone | varchar(20) indexed | |
| code_hash | varchar(128) | hashed OTP |
| expires_at | datetime | ~5 min |
| attempts | smallint | max 5 |
| consumed_at | datetime null | |

## wallet

### Wallet
| field | type | notes |
|-------|------|-------|
| id | uuid pk | |
| user | fk → User one-to-one | |
| balance_minor | bigint default 0 | cached; ledger is truth |
| currency | char(3) default "KES" | |

### LedgerEntry (immutable — append only)
| field | type | notes |
|-------|------|-------|
| id | uuid pk | |
| wallet | fk → Wallet | |
| entry_type | enum | `topup`, `call_charge`, `refund`, `adjustment` |
| amount_minor | bigint | positive = credit, negative = debit |
| balance_after_minor | bigint | running balance snapshot |
| reference_type | varchar | `topup`, `call`, `manual` |
| reference_id | uuid | polymorphic ref |
| idempotency_key | varchar unique | prevents double-credit |
| memo | text | e.g. "M-Pesa STK QGH7..." |
| created_at | datetime | indexed |

## payments

### TopUp
| field | type | notes |
|-------|------|-------|
| id | uuid pk | |
| user | fk → User | |
| method | enum | `mpesa`, `card` |
| amount_minor | bigint | |
| currency | char(3) | |
| status | enum | `pending`, `completed`, `failed`, `expired` |
| provider_ref | varchar | Daraja `CheckoutRequestID` / PSP session id |
| mpesa_phone | varchar(20) null | for STK |
| card_last4 | varchar(4) null | display only |
| failure_reason | text null | |
| completed_at | datetime null | |

## rates

### RateCard
| field | type | notes |
|-------|------|-------|
| id | uuid pk | |
| destination_prefix | varchar(8) | e.g. `2547` mobile, `254` fallback |
| retail_rate_minor | int | KES/min charged to user |
| is_active | bool | |
| effective_from | datetime | versioning |

### ProviderCostRate
| field | type | notes |
|-------|------|-------|
| id | uuid pk | |
| provider | fk → Provider | |
| destination_prefix | varchar(8) | |
| cost_rate_minor | int | wholesale KES/min we pay |
| effective_from | datetime | |

## telephony

### Provider
| field | type | notes |
|-------|------|-------|
| id | uuid pk | |
| name | varchar | e.g. "QatarCom Minutes" |
| kind | enum | `rest_dial`, `sip_trunk`, `access_number` |
| credentials | jsonb | encrypted at rest |
| is_active | bool | |
| health_status | enum | `unknown`, `healthy`, `degraded`, `down` |

### CallSession
| field | type | notes |
|-------|------|-------|
| id | uuid pk | |
| user | fk → User | |
| to_number | varchar(20) | E.164 Kenyan number |
| provider | fk → Provider | |
| provider_call_id | varchar | for CDR matching |
| status | enum | `initiated`, `active`, `ended`, `failed` |
| rate_snapshot_minor | int | KES/min locked at start |
| started_at | datetime null | |
| ended_at | datetime null | |
| duration_seconds | int null | |
| billed_minor | bigint null | amount debited |
| end_reason | varchar null | `user_hangup`, `balance_depleted`, `provider_error` |

## Indexes (beyond PKs)

- `LedgerEntry(wallet, created_at desc)` — history pagination
- `LedgerEntry(reference_type, reference_id)` — idempotent lookups
- `CallSession(user, started_at desc)` — call history
- `TopUp(provider_ref)` unique where not null — webhook dedupe
- `OtpChallenge(phone, expires_at)`
