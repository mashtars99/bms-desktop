/// DiscountSettings — persisted preferences for discount visibility and mode.
///
/// Controls whether per-line and per-document discounts are shown,
/// and whether each uses percentage or flat-amount mode.
/// Stored in SharedPreferences so settings survive app restarts.
///
/// Used by: InvoiceFormScreen, SaleReceiptFormScreen.
library;

import 'package:shared_preferences/shared_preferences.dart';

/// Keys used for SharedPreferences persistence.
const _kLineEnabled = 'discount_settings_line_enabled';
const _kLineIsPercent = 'discount_settings_line_is_percent';
const _kDocEnabled = 'discount_settings_doc_enabled';
const _kDocIsPercent = 'discount_settings_doc_is_percent';

class DiscountSettings {
  /// Whether per-line-item discount column is visible.
  bool lineDiscountEnabled;

  /// Whether per-line discount is in percentage mode (true) or flat amount (false).
  bool lineDiscountIsPercent;

  /// Whether document-level discount row is visible in the totals panel.
  bool docDiscountEnabled;

  /// Whether document-level discount is in percentage mode (true) or flat amount (false).
  bool docDiscountIsPercent;

  DiscountSettings({
    this.lineDiscountEnabled = false,
    this.lineDiscountIsPercent = true,
    this.docDiscountEnabled = false,
    this.docDiscountIsPercent = true,
  });

  /// Load settings from SharedPreferences. Returns defaults if nothing stored.
  static Future<DiscountSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return DiscountSettings(
      lineDiscountEnabled: prefs.getBool(_kLineEnabled) ?? false,
      lineDiscountIsPercent: prefs.getBool(_kLineIsPercent) ?? true,
      docDiscountEnabled: prefs.getBool(_kDocEnabled) ?? false,
      docDiscountIsPercent: prefs.getBool(_kDocIsPercent) ?? true,
    );
  }

  /// Persist current settings to SharedPreferences.
  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kLineEnabled, lineDiscountEnabled);
    await prefs.setBool(_kLineIsPercent, lineDiscountIsPercent);
    await prefs.setBool(_kDocEnabled, docDiscountEnabled);
    await prefs.setBool(_kDocIsPercent, docDiscountIsPercent);
  }

  /// Create a deep copy for use in dialogs (so cancel doesn't mutate original).
  DiscountSettings copy() => DiscountSettings(
    lineDiscountEnabled: lineDiscountEnabled,
    lineDiscountIsPercent: lineDiscountIsPercent,
    docDiscountEnabled: docDiscountEnabled,
    docDiscountIsPercent: docDiscountIsPercent,
  );
}
