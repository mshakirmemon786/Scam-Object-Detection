import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../detection/detector.dart';

/// Persisted user preferences (not the theme: see ThemeController).
class AppSettings extends ChangeNotifier {
  AppSettings(this._prefs) {
    final saved = _prefs?.getString(_kModel);
    _model = ModelKind.values.firstWhere(
      (m) => m.name == saved,
      orElse: () => ModelKind.ssd,
    );
    _onboardingDone = _prefs?.getBool(_kOnboarding) ?? false;
  }

  static const _kModel = 'detection_model';
  static const _kOnboarding = 'onboarding_done';

  final SharedPreferences? _prefs;
  ModelKind _model = ModelKind.ssd;
  bool _onboardingDone = false;

  ModelKind get model => _model;
  bool get onboardingDone => _onboardingDone;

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
