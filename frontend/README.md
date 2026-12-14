# Konvo frontend (Flutter app) (Flutter)

Requires Flutter SDK >= 3.3. Backend API lives in `../backend`.

## Setup

```bash
flutter pub get
# If running on a physical device, point API base URL at your machine's LAN IP:
# lib/services/api_client.dart → ApiClient.baseUrl
flutter run
```

## Structure

```
lib/
├── main.dart                  # app entry, ProviderScope, router
├── config.dart                # env config (API base URL)
├── screens/
│   ├── auth/phone_entry.dart
│   ├── auth/otp_verify.dart
│   ├── home/dialer.dart       # dial pad + balance + rate quote
│   ├── wallet/topup_mpesa.dart
│   ├── wallet/topup_card.dart
│   ├── calls/active_call.dart # in-call UI (timer, balance, end)
│   ├── history/call_history.dart
│   └── profile/profile.dart
├── services/
│   ├── api_client.dart        # Dio + JWT interceptor + refresh
│   ├── auth_service.dart
│   ├── wallet_service.dart
│   ├── payments_service.dart
│   └── telephony_service.dart # wraps SIP/WebRTC plugin — TBD by provider
├── providers/                 # Riverpod providers
└── models/                    # DTOs (freezed/json_serializable)
```

## API base URL

Default: `http://10.0.2.2:8000/api/v1` (Android emulator → host loopback).
For iOS simulator use `http://localhost:8000/api/v1`; for devices use your
machine's LAN IP. Set in `lib/config.dart`.

## Call screen note

The actual audio path depends on the minutes provider's interface
(REST dial vs SIP trunk — see `../docs/05-integrations.md` §4). Until the
provider is chosen, `TelephonyService` is a stub that calls
`POST /telephony/calls/initiate/` and displays returned `session_info`.
