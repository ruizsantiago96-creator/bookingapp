// Modelos heredados de la billetera (se conservan para compatibilidad con perfiles antiguos en Firestore).
class WalletException implements Exception {
  const WalletException(this.message);
  final String message;

  @override
  String toString() => message;
}

class InsufficientFundsException extends WalletException {
  const InsufficientFundsException({int? available, int? requiredTotal})
    : super(
        available == null || requiredTotal == null
            ? 'Saldo insuficiente en tu billetera para cubrir esta estancia.'
            : 'Tienes $available MXN en la billetera. La estancia cuesta '
                  '$requiredTotal MXN. Te faltan ${requiredTotal - available} MXN.',
      );
}

class SavedCard {
  const SavedCard({
    required this.id,
    required this.brand,
    required this.last4,
    required this.holderName,
    required this.expiry,
  });

  final String id;
  final String brand;
  final String last4;
  final String holderName;
  final String expiry;

  static String detectBrand(String digits) {
    final clean = digits.replaceAll(RegExp(r'\D'), '');
    if (clean.startsWith('4')) return 'Visa';
    if (clean.startsWith('5') || clean.startsWith('2')) return 'Mastercard';
    if (clean.startsWith('3')) return 'Amex';
    return 'Visa';
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'brand': brand,
    'last4': last4,
    'holderName': holderName,
    'expiry': expiry,
  };

  factory SavedCard.fromMap(Map<String, dynamic> map) => SavedCard(
    id: (map['id'] as String?) ?? '',
    brand: (map['brand'] as String?) ?? 'Visa',
    last4: (map['last4'] as String?) ?? '0000',
    holderName: (map['holderName'] as String?) ?? 'Titular',
    expiry: (map['expiry'] as String?) ?? '12/29',
  );
}

class WalletTransaction {
  const WalletTransaction({
    required this.id,
    required this.type,
    required this.title,
    required this.amount,
    required this.timestampMs,
  });

  /// 'topup' | 'coupon' | 'payment' | 'refund' | 'withdrawal'
  final String type;
  final String id;
  final String title;
  final int amount;
  final int timestampMs;

  DateTime get createdAt => DateTime.fromMillisecondsSinceEpoch(timestampMs);
  bool get isPositive => amount >= 0;

  Map<String, dynamic> toMap() => {
    'id': id,
    'type': type,
    'title': title,
    'amount': amount,
    'timestampMs': timestampMs,
  };

  factory WalletTransaction.fromMap(Map<String, dynamic> map) =>
      WalletTransaction(
        id: (map['id'] as String?) ?? '',
        type: (map['type'] as String?) ?? 'topup',
        title: (map['title'] as String?) ?? 'Movimiento',
        amount: (map['amount'] as num?)?.toInt() ?? 0,
        timestampMs:
            (map['timestampMs'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch,
      );
}

class WalletState {
  const WalletState({
    this.balance = 0,
    this.withdrawnTotal = 0,
    this.cards = const <SavedCard>[],
    this.redeemedCoupons = const <String>{},
    this.transactions = const <WalletTransaction>[],
  });

  final int balance;
  final int withdrawnTotal;
  final List<SavedCard> cards;
  final Set<String> redeemedCoupons;
  final List<WalletTransaction> transactions;

  WalletState copyWith({
    int? balance,
    int? withdrawnTotal,
    List<SavedCard>? cards,
    Set<String>? redeemedCoupons,
    List<WalletTransaction>? transactions,
  }) {
    return WalletState(
      balance: balance ?? this.balance,
      withdrawnTotal: withdrawnTotal ?? this.withdrawnTotal,
      cards: cards ?? this.cards,
      redeemedCoupons: redeemedCoupons ?? this.redeemedCoupons,
      transactions: transactions ?? this.transactions,
    );
  }
}

class AvailableCoupons {
  static const Map<String, (int amount, String description)> catalog = {
    'BIENVENIDO300': (300, 'Bono de bienvenida de 300 MXN'),
    'VIAJE500': (500, 'Crédito de viaje de 500 MXN'),
    'ESTANCIA200': (200, 'Cupón promocional de 200 MXN'),
  };
}
