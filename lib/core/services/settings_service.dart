/// Settings service — business settings + BIAK settings for desktop.
///
/// Provides read/write access to the business_settings and biak_settings tables.
library;

import '../database/database.dart';
import '../database/type_converters.dart';

/// Manages business-level and BIAK-level configuration.
class SettingsService {
  SettingsService(this._db);

  final DesktopDatabase _db;

  // ── Business Settings (Tax) ──────────────────────────────────────

  /// Get business settings (tax configuration).
  Future<Map<String, dynamic>?> getBusinessSettings(String businessId) async {
    return _db.queryOne(
      'SELECT * FROM business_settings WHERE business_id = ?',
      [businessId],
    );
  }

  /// Update business settings.
  Future<void> updateBusinessSettings({
    required String businessId,
    String? taxLabel,
    String? defaultTaxRate,
    bool? taxInclusivePricing,
  }) async {
    final sets = <String>[];
    final params = <dynamic>[];

    if (taxLabel != null) { sets.add('tax_label = ?'); params.add(taxLabel); }
    if (defaultTaxRate != null) { sets.add('default_tax_rate = ?'); params.add(defaultTaxRate); }
    if (taxInclusivePricing != null) {
      sets.add('tax_inclusive_pricing = ?');
      params.add(boolToSql(taxInclusivePricing));
    }

    if (sets.isEmpty) return;

    sets.add("updated_at = datetime('now')");
    params.add(businessId);

    await _db.execute(
      'UPDATE business_settings SET ${sets.join(', ')} WHERE business_id = ?',
      params,
    );
  }

  // ── BIAK Settings (Module Toggles) ──────────────────────────────

  /// Get BIAK settings (inventory method, toggles, POS layout).
  Future<Map<String, dynamic>?> getBiakSettings(String businessId) async {
    return _db.queryOne(
      'SELECT * FROM biak_settings WHERE business_id = ?',
      [businessId],
    );
  }

  /// Update BIAK settings.
  Future<void> updateBiakSettings({
    required String businessId,
    String? defaultInventoryMethod,
    bool? enableTax,
    bool? enableBarcode,
    bool? enableLowStockAlerts,
    String? posLayout,
  }) async {
    final sets = <String>[];
    final params = <dynamic>[];

    if (defaultInventoryMethod != null) {
      sets.add('default_inventory_method = ?');
      params.add(defaultInventoryMethod);
    }
    if (enableTax != null) { sets.add('enable_tax = ?'); params.add(boolToSql(enableTax)); }
    if (enableBarcode != null) { sets.add('enable_barcode = ?'); params.add(boolToSql(enableBarcode)); }
    if (enableLowStockAlerts != null) {
      sets.add('enable_low_stock_alerts = ?');
      params.add(boolToSql(enableLowStockAlerts));
    }
    if (posLayout != null) { sets.add('pos_layout = ?'); params.add(posLayout); }

    if (sets.isEmpty) return;

    sets.add("updated_at = datetime('now')");
    params.add(businessId);

    await _db.execute(
      'UPDATE biak_settings SET ${sets.join(', ')} WHERE business_id = ?',
      params,
    );
  }
}
