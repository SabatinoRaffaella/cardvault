import 'package:flutter/foundation.dart';
import '../model/notification_preferences.dart';
import '../service/notification_preferences_service.dart';

class NotificationPreferencesController extends ChangeNotifier {
  NotificationPreferencesController({NotificationPreferencesService? service})
      : _service = service ?? NotificationPreferencesService();
  final NotificationPreferencesService _service;
  NotificationPreferences preferences = const NotificationPreferences();
  bool loading = true, saving = false, _disposed = false;
  bool loaded = false;
  String? error;
  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      preferences = await _service.load();
      loaded = true;
    } catch (_) {
      error = 'Impossibile caricare le preferenze.';
    }
    if (_disposed) return;
    loading = false;
    notifyListeners();
  }

  Future<void> save(NotificationPreferences value) async {
    if (loading || saving || !loaded || _disposed) return;
    saving = true;
    error = null;
    notifyListeners();
    try {
      await _service.save(value);
      if (!_disposed) preferences = value;
    } on NotificationPermissionDenied {
      if (!_disposed) {
        error =
            'Consenti le notifiche nelle impostazioni Android e riprova. Gli avvisi nel diario restano disponibili.';
      }
    } catch (_) {
      if (!_disposed) error = 'Salvataggio non riuscito. Riprova.';
    }
    if (_disposed) return;
    saving = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
