import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../detection/detector.dart';

/// Persisted user preferences (not the theme: see ThemeController).
class AppSettings extends ChangeNotifier {
  AppSettings(this._prefs) {
    final saved = _prefs?.getString(_kModel);
    _model = ModelKind.values.firstWhere(
      (m) => m.name == saved,
      orElse: () => ModelKind.efficientdet,
    );
    _showSpeed = _prefs?.getBool(_kSpeed) ?? false;
    _threads = (_prefs?.getInt(_kThreads) ?? 4) == 2 ? 2 : 4;
    _xnnpack = _prefs?.getBool(_kXnn) ?? true;
    _onboardingDone = _prefs?.getBool(_kOnboarding) ?? false;
  }

  static const _kModel = 'detection_model';
  static const _kOnboarding = 'onboarding_done';
  static const _kSpeed = 'show_detection_speed';
  static const _kThreads = 'detection_threads';
  static const _kXnn = 'detection_xnnpack';

  final SharedPreferences? _prefs;
  ModelKind _model = ModelKind.efficientdet;
  bool _onboardingDone = false;
  bool _showSpeed = false;
  int _threads = 4;
  bool _xnnpack = true;

  ModelKind get model => _model;
  bool get onboardingDone => _onboardingDone;

  /// Off by default: shows milliseconds per detection on the camera.
  bool get showSpeed => _showSpeed;

  /// CPU threads for the model (2 or 4).
  int get threads => _threads;

  /// XNNPACK optimised CPU kernels (falls back to plain CPU if unavailable).
  bool get xnnpack => _xnnpack;

  Future<void> setShowSpeed(bool v) async {
    if (v == _showSpeed) return;
    _showSpeed = v;
    notifyListeners();
    await _prefs?.setBool(_kSpeed, v);
  }

  Future<void> setThreads(int v) async {
    if (v == _threads) return;
    _threads = v;
    notifyListeners();
    await _prefs?.setInt(_kThreads, v);
  }

  Future<void> setXnnpack(bool v) async {
    if (v == _xnnpack) return;
    _xnnpack = v;
    notifyListeners();
    await _prefs?.setBool(_kXnn, v);
  }

  Future<void> setModel(ModelKind m) async {
    if (m == _model) return;
    _model = m;
    notifyListeners();
    await _prefs?.setString(_kModel, m.name);
  }

  Future<void> completeOnboarding() async {
    if (_onboardingDone) return;
    _onboardingDone = true;
    notifyListeners();
    await _prefs?.setBool(_kOnboarding, true);
  }
}
