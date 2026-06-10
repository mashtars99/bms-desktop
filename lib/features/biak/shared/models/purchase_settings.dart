/// PurchaseSettings — persisted preferences for purchase transaction features.
///
/// Controls whether the serial/lot number column is visible on
/// purchase-direction line items (Bill, Purchase Receipt).
/// Stored in SharedPreferences so settings survive app restarts.
///
/// Pattern mirrors [DiscountSettings] for consistency.
///
/// Used by: BillFormScreen, PurchaseReceiptFormScreen.
library;

import 'package:shared_preferences/shared_preferences.dart';

/// Keys used for SharedPreferences persistence.
const _kSerialEnabled = 'purchase_settings_serial_enabled';

class PurchaseSettings {
  /// Whether to show the serial/lot number column on purchase line items
  /// for Specific Identification inventory items.
  bool serialNumberEnabled;

  PurchaseSettings({this.serialNumberEnabled = false});

  /// Load settings from SharedPreferences. Returns defaults if nothing stored.
  static Future<PurchaseSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return PurchaseSettings(
      serialNumberEnabled: prefs.getBool(_kSerialEnabled) ?? false,
    );
  }

  /// Persist current settings to SharedPreferences.
  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kSerialEnabled, serialNumberEnabled);
  }

  /// Create a deep copy for use in dialogs (so cancel doesn't mutate original).
  PurchaseSettings copy() =>
      PurchaseSettings(serialNumberEnabled: serialNumberEnabled);
}
