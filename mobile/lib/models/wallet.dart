/// Wallet + earnings snapshot (Step 5).
class WalletState {
  const WalletState({
    this.coins = 0,
    this.diamonds = 0,
    this.totalPurchased = 0,
    this.totalSpent = 0,
    this.points = 0,
    this.pendingPoints = 0,
    this.diamondsEarned = 0,
    this.coinsPerPoint = 100,
    this.withdrawMinimumPoints = 10000,
  });

  final int coins;
  final int diamonds;
  final int totalPurchased;
  final int totalSpent;
  final int points;
  final int pendingPoints;
  final int diamondsEarned;
  final int coinsPerPoint;
  final int withdrawMinimumPoints;

  double get pointsValueUsd => points / coinsPerPoint;
  bool get canWithdraw => points >= withdrawMinimumPoints;

  WalletState copyWith({
    int? coins,
    int? diamonds,
    int? totalPurchased,
    int? totalSpent,
    int? points,
    int? pendingPoints,
    int? diamondsEarned,
  }) =>
      WalletState(
        coins: coins ?? this.coins,
        diamonds: diamonds ?? this.diamonds,
        totalPurchased: totalPurchased ?? this.totalPurchased,
        totalSpent: totalSpent ?? this.totalSpent,
        points: points ?? this.points,
        pendingPoints: pendingPoints ?? this.pendingPoints,
        diamondsEarned: diamondsEarned ?? this.diamondsEarned,
        coinsPerPoint: coinsPerPoint,
        withdrawMinimumPoints: withdrawMinimumPoints,
      );

  factory WalletState.fromJson(Map<String, dynamic> json) {
    final wallet = json['wallet'] as Map<String, dynamic>? ?? const {};
    final earnings = json['earnings'] as Map<String, dynamic>? ?? const {};
    final rules = json['rules'] as Map<String, dynamic>? ?? const {};
    return WalletState(
      coins: (wallet['coins'] as num?)?.toInt() ?? 0,
      diamonds: (wallet['diamonds'] as num?)?.toInt() ?? 0,
      totalPurchased: (wallet['totalPurchased'] as num?)?.toInt() ?? 0,
      totalSpent: (wallet['totalSpent'] as num?)?.toInt() ?? 0,
      points: (earnings['points'] as num?)?.toInt() ?? 0,
      pendingPoints: (earnings['pendingPoints'] as num?)?.toInt() ?? 0,
      diamondsEarned: (earnings['diamondsEarned'] as num?)?.toInt() ?? 0,
      coinsPerPoint: (rules['coinsPerPoint'] as num?)?.toInt() ?? 100,
      withdrawMinimumPoints: (rules['withdrawMinimumPoints'] as num?)?.toInt() ?? 10000,
    );
  }
}

/// One row of the purchase / spend history.
class WalletTransaction {
  const WalletTransaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.balanceAfter,
    required this.description,
    required this.createdAt,
  });

  final String id;
  final String type;
  final int amount;
  final int balanceAfter;
  final String description;
  final DateTime createdAt;

  bool get isCredit => amount > 0;

  factory WalletTransaction.fromJson(Map<String, dynamic> json) => WalletTransaction(
        id: json['id'] as String? ?? json['_id'] as String? ?? '',
        type: json['type'] as String? ?? '',
        amount: (json['amount'] as num?)?.toInt() ?? 0,
        balanceAfter: (json['balanceAfter'] as num?)?.toInt() ?? 0,
        description: json['description'] as String? ?? '',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}

/// Coin bundle offered for purchase.
class CoinPackage {
  const CoinPackage({
    required this.packageId,
    required this.coins,
    required this.priceCents,
    this.bonus = 0,
  });

  final String packageId;
  final int coins;
  final int priceCents;
  final int bonus;

  int get totalCoins => coins + bonus;
  String get priceLabel => '\$${(priceCents / 100).toStringAsFixed(2)}';

  factory CoinPackage.fromJson(Map<String, dynamic> json) => CoinPackage(
        packageId: json['packageId'] as String? ?? '',
        coins: (json['coins'] as num?)?.toInt() ?? 0,
        priceCents: (json['priceCents'] as num?)?.toInt() ?? 0,
        bonus: (json['bonus'] as num?)?.toInt() ?? 0,
      );
}
