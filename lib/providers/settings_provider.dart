import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsProvider extends ChangeNotifier {
  static const String _keyUserName = 'user_name';
  static const String _keyHasOnboarded = 'has_onboarded';
  static const String _keyHideBalance = 'hide_balance';
  static const String _keyLastWalletId = 'last_wallet_id';

  SharedPreferences? _prefs;

  String _userName = '';
  bool _hasOnboarded = false;
  bool _hideBalance = false;
  int? _lastWalletId;
  bool _isLoaded = false;

  String get userName => _userName;
  bool get hasOnboarded => _hasOnboarded;
  bool get hideBalance => _hideBalance;
  int? get lastWalletId => _lastWalletId;
  bool get isLoaded => _isLoaded;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    _userName = _prefs!.getString(_keyUserName) ?? '';
    _hasOnboarded = _prefs!.getBool(_keyHasOnboarded) ?? false;
    _hideBalance = _prefs!.getBool(_keyHideBalance) ?? false;
    _lastWalletId = _prefs!.getInt(_keyLastWalletId);
    _isLoaded = true;
    notifyListeners();
  }

  Future<void> completeOnboarding({
    required String userName,
    int? initialWalletId,
  }) async {
    final String trimmed = userName.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Tên không được để trống.');
    }
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    await prefs.setString(_keyUserName, trimmed);
    await prefs.setBool(_keyHasOnboarded, true);
    if (initialWalletId != null) {
      await prefs.setInt(_keyLastWalletId, initialWalletId);
      _lastWalletId = initialWalletId;
    }
    _userName = trimmed;
    _hasOnboarded = true;
    notifyListeners();
  }

  Future<void> updateUserName(String name) async {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Tên không được để trống.');
    }
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    await prefs.setString(_keyUserName, trimmed);
    _userName = trimmed;
    notifyListeners();
  }

  Future<void> toggleHideBalance() async {
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    _hideBalance = !_hideBalance;
    await prefs.setBool(_keyHideBalance, _hideBalance);
    notifyListeners();
  }

  Future<void> setLastWalletId(int walletId) async {
    if (_lastWalletId == walletId) return;
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    await prefs.setInt(_keyLastWalletId, walletId);
    _lastWalletId = walletId;
    notifyListeners();
  }

  Future<void> applyRestoredSettings({
    required String userName,
    required bool hideBalance,
    int? defaultWalletId,
  }) async {
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    _userName = userName.trim();
    _hasOnboarded = true;
    _hideBalance = hideBalance;
    _lastWalletId = defaultWalletId;

    await prefs.setString(_keyUserName, _userName);
    await prefs.setBool(_keyHasOnboarded, true);
    await prefs.setBool(_keyHideBalance, _hideBalance);
    if (defaultWalletId != null) {
      await prefs.setInt(_keyLastWalletId, defaultWalletId);
    } else {
      await prefs.remove(_keyLastWalletId);
    }
    notifyListeners();
  }

  Future<void> resetAll() async {
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    await prefs.remove(_keyUserName);
    await prefs.setBool(_keyHasOnboarded, false);
    await prefs.setBool(_keyHideBalance, false);
    await prefs.remove(_keyLastWalletId);
    _userName = '';
    _hasOnboarded = false;
    _hideBalance = false;
    _lastWalletId = null;
    notifyListeners();
  }
}
