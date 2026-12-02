import 'package:flutter/services.dart';

/// Asks the native Android home-screen widget to re-read the database.
///
/// Refreshing the widget is best-effort: failures are swallowed so a widget
/// problem can never break saving or editing app data. Other platforms are
/// silently ignored.
class LoanWidgetService {
  const LoanWidgetService();

  static const MethodChannel _channel = MethodChannel(
    'com.money.moneytrack/loan_widget',
  );

  static bool _available = true;

  Future<void> refresh() async {
    if (!_available) return;
    try {
      await _channel.invokeMethod<void>('refresh');
    } on MissingPluginException {
      _available = false;
    } catch (_) {
      // Ignore — the widget will still refresh on its own schedule.
    }
  }
}
