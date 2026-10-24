import 'package:flutter/foundation.dart';

import '../models/wallet.dart';
import '../services/api_service.dart';

/// In-app wallet, purchase history and host earnings (Step 5).
class WalletProvider extends ChangeNotifier {
  final ApiService _api = ApiService.instance;

  WalletState _wallet = const WalletState();
  List<WalletTransaction> _history = [];
  List<CoinPackage> _packages = [];
  List<Map<String, dynamic>> _withdrawals = [];

  Map<String, dynamic> _earningsSummary = const {'points': 0, 'diamonds': 0, 'count': 0};

  bool _loading = false;
  bool _busy = false;
  String? _error;

  WalletState get wallet => _wallet;
  List<WalletTransaction> get history => List.unmodifiable(_history);
  List<CoinPackage> get packages => List.unmodifiable(_packages);
  List<Map<String, dynamic>> get withdrawals => List.unmodifiable(_withdrawals);
  Map<String, dynamic> get earningsSummary => _earningsSummary;
  bool get loading => _loading;
  bool get busy => _busy;
  String? get error => _error;

  Future<void> loadAll() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _api.wallet(),
        _api.walletHistory(),
        _api.packages(),
        _api.earnings(),
      ]);

      final walletRes = results[0] as Map<String, dynamic>;
      _wallet = WalletState.fromJson(walletRes);

      final hist = (results[1]['history'] as List? ?? const []).cast<Map<String, dynamic>>();
      _history = hist.map(WalletTransaction.fromJson).toList();

      _packages = ((results[2]['packages'] as List? ?? const []) as List)
          .cast<Map<String, dynamic>>()
          .map(CoinPackage.fromJson)
          .toList();

      final earn = results[3] as Map<String, dynamic>;
      _wallet = _wallet.copyWith(
        points: (earn['earnings'] as Map<String, dynamic>?)?['points'],
        pendingPoints: (earn['earnings'] as Map<String, dynamic>?)?['pendingPoints'],
        diamondsEarned: (earn['earnings'] as Map<String, dynamic>?)?['diamondsEarned'],
        diamonds: earn['diamonds'] as int?,
      );
      _earningsSummary = (earn['last30Days'] as Map<String, dynamic>?) ?? const {};
      _withdrawals = ((earn['withdrawals'] as List? ?? const []) as List).cast<Map<String, dynamic>>();
    } on ApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> loadHistory({String? type}) async {
    try {
      final res = await _api.walletHistory(type: type);
      _history = ((res['history'] as List? ?? const []) as List)
          .cast<Map<String, dynamic>>()
          .map(WalletTransaction.fromJson)
          .toList();
      notifyListeners();
    } catch (_) {}
  }

  /// Simulated purchase: call after the payment gateway confirms.
  Future<bool> purchase(CoinPackage pack, {String? paymentReference}) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.topUp(pack.packageId, paymentReference: paymentReference);
      _wallet = _wallet.copyWith(
        coins: res['balance'] as int?,
        totalPurchased: _wallet.totalPurchased + (res['credited'] as int? ?? 0),
      );
      await loadHistory(type: 'topup');
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Host converts points into a withdrawal request.
  Future<bool> withdraw({required int points, required String method, Map<String, dynamic>? accountDetails}) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _api.withdraw(points: points, method: method, accountDetails: accountDetails);
      final balance = res['balance'] as Map<String, dynamic>?;
      _wallet = _wallet.copyWith(
        points: balance?['points'] as int?,
        pendingPoints: balance?['pending'] as int?,
      );
      await loadAll();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Applied from `wallet:updated` socket events while in a room.
  void applyRealtime({int? coins, int? diamonds, int? points}) {
    _wallet = _wallet.copyWith(coins: coins, diamonds: diamonds, points: points);
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
