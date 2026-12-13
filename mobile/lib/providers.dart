import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'services/wallet_service.dart';

/// Current wallet balance in minor units (KES cents).
final balanceProvider = FutureProvider.autoDispose<int>(
  (ref) => WalletService().balanceMinor(),
);

/// Format minor units as a KES string, e.g. 4500 → "KES 45.00".
String kes(int minor) => 'KES ${(minor / 100).toStringAsFixed(2)}';
