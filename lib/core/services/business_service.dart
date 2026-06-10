/// Business service — single-business management for desktop.
///
/// Desktop is single-business: only one row ever exists in `businesses`.
/// On first setup, creates the business row along with default settings
/// rows (business_settings, biak_settings, document_settings).
library;

import 'package:uuid/uuid.dart';

import '../database/database.dart';
import '../models/business.dart';

/// Manages the single desktop business and its initial setup.
class BusinessService {
  BusinessService(this._db);

  final DesktopDatabase _db;
  static const _uuid = Uuid();

  /// Creates the business and all associated default settings rows.
  ///
  /// Called once during the setup wizard. Desktop only supports
  /// a single business — calling this when one exists is a no-op.
  Future<Business> createBusiness({
    required String name,
    required String currency,
    String? category,
    String? businessType,
    String? phone,
    String? address,
    String? email,
    String? logo,
    String timezone = 'UTC',
  }) async {
    // Check if a business already exists.
    final existing = await getBusiness();
    if (existing != null) return existing;

    final businessId = _uuid.v4();
    final now = DateTime.now().toIso8601String();

    await _db.execute(
      '''INSERT INTO businesses
         (id, name, category, business_type, phone, address, email, logo, currency, timezone, is_active, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1, ?, ?)''',
      [businessId, name, category, businessType, phone, address, email, logo, currency, timezone, now, now],
    );

    // Create default settings rows.
    await _db.execute(
      '''INSERT INTO business_settings (id, business_id, created_at, updated_at)
         VALUES (?, ?, ?, ?)''',
      [_uuid.v4(), businessId, now, now],
    );

    await _db.execute(
      '''INSERT INTO biak_settings (id, business_id, created_at, updated_at)
         VALUES (?, ?, ?, ?)''',
      [_uuid.v4(), businessId, now, now],
    );

    await _db.execute(
      '''INSERT INTO document_settings (id, business_id, created_at, updated_at)
         VALUES (?, ?, ?, ?)''',
      [_uuid.v4(), businessId, now, now],
    );

    return (await getBusiness())!;
  }

  /// Returns the single business, or null if not yet set up.
  Future<Business?> getBusiness() async {
    final row = await _db.queryOne('SELECT * FROM businesses LIMIT 1');
    return row != null ? Business.fromJson(row) : null;
  }

  /// Updates the business profile fields.
  Future<Business?> updateBusiness({
    String? name,
    String? category,
    String? businessType,
    String? phone,
    String? address,
    String? email,
    String? logo,
    String? currency,
    String? timezone,
  }) async {
    final sets = <String>[];
    final params = <dynamic>[];

    if (name != null) { sets.add('name = ?'); params.add(name); }
    if (category != null) { sets.add('category = ?'); params.add(category); }
    if (businessType != null) { sets.add('business_type = ?'); params.add(businessType); }
    if (phone != null) { sets.add('phone = ?'); params.add(phone); }
    if (address != null) { sets.add('address = ?'); params.add(address); }
    if (email != null) { sets.add('email = ?'); params.add(email); }
    if (logo != null) { sets.add('logo = ?'); params.add(logo); }
    if (currency != null) { sets.add('currency = ?'); params.add(currency); }
    if (timezone != null) { sets.add('timezone = ?'); params.add(timezone); }

    if (sets.isEmpty) return getBusiness();

    sets.add("updated_at = datetime('now')");

    await _db.execute(
      'UPDATE businesses SET ${sets.join(', ')}',
      params,
    );

    return getBusiness();
  }
}
