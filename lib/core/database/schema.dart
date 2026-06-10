/// SQLite schema for BMS Desktop — translated from PostgreSQL.
///
/// Source: backend/db/migrations/20260527081448_initial.sql (878 lines)
///
/// Only BIAK-relevant tables are included. Excluded:
///   - users, sessions, password_reset_tokens, email_verification_tokens (no auth)
///   - memberships (no teams)
///   - subscriptions (replaced by local license)
///   - live_shares (no collaboration)
///   - notifications (no push)
///   - business_cache_versions (no server cache invalidation)
///   - system_settings, admin_audit_logs, announcements (admin-only)
///   - All materialized views (computed on-demand for single-user)
///
/// Type mappings:
///   PostgreSQL UUID           → TEXT (stored as string, generated in Dart via uuid package)
///   PostgreSQL NUMERIC(15,2)  → TEXT (stored as decimal string, parsed via Dart Decimal)
///   PostgreSQL NUMERIC(15,4)  → TEXT (stored as decimal string)
///   PostgreSQL TIMESTAMPTZ    → TEXT (ISO 8601 string)
///   PostgreSQL JSONB          → TEXT (JSON string, parsed via dart:convert)
///   PostgreSQL ENUM           → TEXT with CHECK constraint
///   PostgreSQL BOOLEAN        → INTEGER (0 or 1)
///   PostgreSQL DATE           → TEXT (YYYY-MM-DD string)
///   PostgreSQL SERIAL         → INTEGER PRIMARY KEY AUTOINCREMENT
library;

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Creates all BIAK tables in the SQLite database.
///
/// Called once on first database creation. All subsequent schema changes
/// are handled via [DesktopMigrations].
class DesktopSchema {
  DesktopSchema._();

  /// Creates all tables, indexes, and seed data.
  static Future<void> createAll(Database db) async {
    await _createBusinessesTable(db);
    await _createPartiesTable(db);
    await _createProjectsTable(db);
    await _createItemsTable(db);
    await _createExpenseCategoriesTable(db);
    await _createBankAccountsTable(db);
    await _createTransactionsTable(db);
    await _createTransactionLinesTable(db);
    await _createStockMovementsTable(db);
    await _createLotsTable(db);
    await _createDenormalizationTables(db);
    await _createSettingsTables(db);
    await _createAuditLogTable(db);
    await _createLicenseTable(db);
    await _createSchemaVersionTable(db);
  }

  // ═══════════════════════════════════════════════════════════════════
  // §2.3 — Businesses (single row for desktop)
  // ═══════════════════════════════════════════════════════════════════

  static Future<void> _createBusinessesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS businesses (
        id            TEXT PRIMARY KEY NOT NULL,
        name          TEXT NOT NULL,
        logo          TEXT,
        address       TEXT,
        phone         TEXT,
        email         TEXT,
        category      TEXT,
        business_type TEXT,
        currency      TEXT NOT NULL DEFAULT 'PKR',
        timezone      TEXT NOT NULL DEFAULT 'UTC',
        is_active     INTEGER NOT NULL DEFAULT 1,
        created_at    TEXT NOT NULL DEFAULT (datetime('now')),
        updated_at    TEXT NOT NULL DEFAULT (datetime('now'))
      )
    ''');
  }

  // ═══════════════════════════════════════════════════════════════════
  // §7.1.2 — Parties
  // ═══════════════════════════════════════════════════════════════════

  static Future<void> _createPartiesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS parties (
        id              TEXT PRIMARY KEY NOT NULL,
        business_id     TEXT NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
        name            TEXT NOT NULL,
        party_type      TEXT NOT NULL CHECK (party_type IN ('customer', 'vendor', 'both')),
        phone           TEXT,
        address         TEXT,
        notes           TEXT,
        is_active       INTEGER NOT NULL DEFAULT 1,
        current_balance TEXT NOT NULL DEFAULT '0.00',
        created_at      TEXT NOT NULL DEFAULT (datetime('now')),
        updated_at      TEXT NOT NULL DEFAULT (datetime('now'))
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_parties_business ON parties(business_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_parties_type ON parties(business_id, party_type)',
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // §7.1.3 — Projects
  // ═══════════════════════════════════════════════════════════════════

  static Future<void> _createProjectsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS projects (
        id          TEXT PRIMARY KEY NOT NULL,
        business_id TEXT NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
        name        TEXT NOT NULL,
        description TEXT,
        party_id    TEXT REFERENCES parties(id),
        is_active   INTEGER NOT NULL DEFAULT 1,
        created_at  TEXT NOT NULL DEFAULT (datetime('now')),
        updated_at  TEXT NOT NULL DEFAULT (datetime('now'))
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_projects_business ON projects(business_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_projects_party ON projects(party_id)',
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // §7.2.3 — Items
  // ═══════════════════════════════════════════════════════════════════

  static Future<void> _createItemsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS items (
        id                   TEXT PRIMARY KEY NOT NULL,
        business_id          TEXT NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
        name                 TEXT NOT NULL,
        sku                  TEXT,
        barcode              TEXT,
        item_type            TEXT NOT NULL CHECK (item_type IN ('inventory_item', 'non_inventory_item', 'service')),
        unit_of_measure      TEXT DEFAULT 'pcs',
        purchase_price       TEXT NOT NULL DEFAULT '0.00',
        sale_price           TEXT NOT NULL DEFAULT '0.00',
        tax_rate             TEXT NOT NULL DEFAULT '0.00',
        inventory_method     TEXT CHECK (inventory_method IS NULL OR inventory_method IN ('fifo', 'weighted_average', 'specific_id')),
        low_stock_alert      INTEGER,
        purchase_description TEXT,
        sale_description     TEXT,
        is_active            INTEGER NOT NULL DEFAULT 1,
        average_cost         TEXT DEFAULT '0.00',
        quantity             TEXT DEFAULT '0.0000',
        created_at           TEXT NOT NULL DEFAULT (datetime('now')),
        updated_at           TEXT NOT NULL DEFAULT (datetime('now')),
        UNIQUE (business_id, sku),
        UNIQUE (business_id, barcode)
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_items_business ON items(business_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_items_type ON items(business_id, item_type)',
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // §7.4 — Expense Categories
  // ═══════════════════════════════════════════════════════════════════

  static Future<void> _createExpenseCategoriesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS expense_categories (
        id          TEXT PRIMARY KEY NOT NULL,
        business_id TEXT NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
        name        TEXT NOT NULL,
        description TEXT,
        is_active   INTEGER NOT NULL DEFAULT 1,
        created_at  TEXT NOT NULL DEFAULT (datetime('now')),
        updated_at  TEXT NOT NULL DEFAULT (datetime('now'))
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_expense_categories_business ON expense_categories(business_id)',
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // §7.6 — Bank Accounts
  // ═══════════════════════════════════════════════════════════════════

  static Future<void> _createBankAccountsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS bank_accounts (
        id              TEXT PRIMARY KEY NOT NULL,
        business_id     TEXT NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
        name            TEXT NOT NULL,
        bank_name       TEXT NOT NULL,
        account_number  TEXT,
        iban            TEXT,
        is_active       INTEGER NOT NULL DEFAULT 1,
        current_balance TEXT NOT NULL DEFAULT '0.00',
        created_at      TEXT NOT NULL DEFAULT (datetime('now')),
        updated_at      TEXT NOT NULL DEFAULT (datetime('now'))
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_bank_accounts_business ON bank_accounts(business_id)',
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // §7.3.2 — Transactions
  // ═══════════════════════════════════════════════════════════════════

  static Future<void> _createTransactionsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS transactions (
        id                 TEXT PRIMARY KEY NOT NULL,
        business_id        TEXT NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
        transaction_type   TEXT NOT NULL CHECK (transaction_type IN (
          'sale_on_credit', 'sale_on_cash',
          'purchase_on_credit', 'purchase_on_cash',
          'sale_return', 'purchase_return',
          'quick_sale', 'quick_sale_return',
          'payment_received', 'payment_sent',
          'expense',
          'capital_addition', 'capital_withdrawal',
          'cash_deposit', 'cash_withdrawal',
          'bank_transfer',
          'quantity_adjustment',
          'opening'
        )),
        transaction_number TEXT NOT NULL,
        date               TEXT NOT NULL,
        due_date           TEXT,
        party_id           TEXT REFERENCES parties(id),
        subtotal           TEXT NOT NULL DEFAULT '0.00',
        discount_amount    TEXT NOT NULL DEFAULT '0.00',
        tax_amount         TEXT NOT NULL DEFAULT '0.00',
        total_amount       TEXT NOT NULL DEFAULT '0.00',
        paid_via           TEXT,
        bank_account_id    TEXT,
        expense_category_id TEXT,
        notes              TEXT,
        terms              TEXT,
        details            TEXT,
        created_by         TEXT NOT NULL DEFAULT 'local_user',
        created_at         TEXT NOT NULL DEFAULT (datetime('now')),
        updated_at         TEXT NOT NULL DEFAULT (datetime('now')),
        UNIQUE (business_id, transaction_number)
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_business ON transactions(business_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_date ON transactions(business_id, date)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_party ON transactions(party_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_type ON transactions(business_id, transaction_type)',
    );
    // Covers most filter patterns for transaction listing.
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_business_date_type ON transactions(business_id, date DESC, transaction_type)',
    );
    // Transaction number generation (MAX lookup).
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_number_generation ON transactions(business_id, transaction_type, created_at DESC)',
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // §7.3.3 — Transaction Line Items
  // ═══════════════════════════════════════════════════════════════════

  static Future<void> _createTransactionLinesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS transaction_lines (
        id               TEXT PRIMARY KEY NOT NULL,
        transaction_id   TEXT NOT NULL REFERENCES transactions(id) ON DELETE CASCADE,
        item_id          TEXT REFERENCES items(id),
        description      TEXT,
        quantity         TEXT NOT NULL,
        unit_of_measure  TEXT NOT NULL DEFAULT 'pcs',
        unit_price       TEXT NOT NULL,
        discount_percent TEXT NOT NULL DEFAULT '0.00',
        discount_amount  TEXT NOT NULL DEFAULT '0.00',
        tax_rate         TEXT NOT NULL DEFAULT '0.00',
        tax_amount       TEXT NOT NULL DEFAULT '0.00',
        line_total       TEXT NOT NULL DEFAULT '0.00',
        cogs             TEXT NOT NULL DEFAULT '0.0000',
        lot_id           TEXT,
        sort_order       INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transaction_lines_transaction ON transaction_lines(transaction_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transaction_lines_item ON transaction_lines(item_id)',
    );
    // Covering index for item reporting.
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transaction_lines_covering ON transaction_lines(item_id, transaction_id, quantity, unit_price, line_total, cogs)',
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // §7.8.1 — Stock Movements
  // ═══════════════════════════════════════════════════════════════════

  static Future<void> _createStockMovementsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS stock_movements (
        id             TEXT PRIMARY KEY NOT NULL,
        business_id    TEXT NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
        item_id        TEXT NOT NULL REFERENCES items(id),
        transaction_id TEXT NOT NULL REFERENCES transactions(id) ON DELETE CASCADE,
        movement_type  TEXT NOT NULL CHECK (movement_type IN (
          'purchase', 'sale', 'purchase_return', 'sale_return', 'adjustment', 'opening'
        )),
        date           TEXT NOT NULL,
        quantity_in    TEXT NOT NULL DEFAULT '0.0000',
        quantity_out   TEXT NOT NULL DEFAULT '0.0000',
        unit_cost      TEXT NOT NULL DEFAULT '0.00',
        lot_id         TEXT,
        created_at     TEXT NOT NULL DEFAULT (datetime('now'))
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_stock_movements_business ON stock_movements(business_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_stock_movements_item ON stock_movements(item_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_stock_movements_transaction ON stock_movements(transaction_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_stock_movements_business_date_item ON stock_movements(business_id, date, item_id)',
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // §7.8.2 — Lots (FIFO / Specific ID)
  // ═══════════════════════════════════════════════════════════════════

  static Future<void> _createLotsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS lots (
        id                 TEXT PRIMARY KEY NOT NULL,
        business_id        TEXT NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
        item_id            TEXT NOT NULL REFERENCES items(id),
        lot_number         TEXT,
        serial_number      TEXT,
        quantity           TEXT NOT NULL,
        quantity_remaining TEXT NOT NULL,
        unit_cost          TEXT NOT NULL,
        date               TEXT NOT NULL,
        transaction_id     TEXT NOT NULL REFERENCES transactions(id) ON DELETE CASCADE,
        created_at         TEXT NOT NULL DEFAULT (datetime('now')),
        updated_at         TEXT NOT NULL DEFAULT (datetime('now'))
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_lots_item ON lots(item_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_lots_business ON lots(business_id)',
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // Denormalization Tables
  // ═══════════════════════════════════════════════════════════════════

  static Future<void> _createDenormalizationTables(Database db) async {
    // Links transactions to bank accounts with signed amounts.
    // role: 'primary' = direct payment/receipt, 'source' = outgoing transfer,
    //        'target' = incoming transfer
    // signed_amount: positive = money into account, negative = money out
    await db.execute('''
      CREATE TABLE IF NOT EXISTS bank_account_transactions (
        id              TEXT PRIMARY KEY NOT NULL,
        bank_account_id TEXT NOT NULL REFERENCES bank_accounts(id) ON DELETE CASCADE,
        transaction_id  TEXT NOT NULL REFERENCES transactions(id) ON DELETE CASCADE,
        business_id     TEXT NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
        role            TEXT NOT NULL CHECK (role IN ('primary', 'source', 'target')),
        signed_amount   TEXT NOT NULL,
        date            TEXT NOT NULL,
        UNIQUE (bank_account_id, transaction_id, role)
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_bat_account ON bank_account_transactions(bank_account_id, date DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_bat_txn ON bank_account_transactions(transaction_id)',
    );

    // Links expense transactions to their category.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS expense_category_transactions (
        expense_category_id TEXT NOT NULL REFERENCES expense_categories(id) ON DELETE CASCADE,
        transaction_id      TEXT NOT NULL REFERENCES transactions(id) ON DELETE CASCADE,
        business_id         TEXT NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
        date                TEXT NOT NULL,
        total_amount        TEXT NOT NULL,
        PRIMARY KEY (expense_category_id, transaction_id)
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_ect_category ON expense_category_transactions(expense_category_id, date DESC)',
    );

    // Links sale/purchase transactions to their project.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS project_transactions (
        project_id     TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
        transaction_id TEXT NOT NULL REFERENCES transactions(id) ON DELETE CASCADE,
        business_id    TEXT NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
        date           TEXT NOT NULL,
        total_amount   TEXT NOT NULL,
        PRIMARY KEY (project_id, transaction_id)
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_pt_project ON project_transactions(project_id, date DESC)',
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // Settings Tables
  // ═══════════════════════════════════════════════════════════════════

  static Future<void> _createSettingsTables(Database db) async {
    // §9 — Business Settings (tax config).
    await db.execute('''
      CREATE TABLE IF NOT EXISTS business_settings (
        id                   TEXT PRIMARY KEY NOT NULL,
        business_id          TEXT NOT NULL UNIQUE REFERENCES businesses(id) ON DELETE CASCADE,
        tax_label            TEXT NOT NULL DEFAULT 'GST',
        default_tax_rate     TEXT NOT NULL DEFAULT '0.00',
        tax_inclusive_pricing INTEGER NOT NULL DEFAULT 0,
        created_at           TEXT NOT NULL DEFAULT (datetime('now')),
        updated_at           TEXT NOT NULL DEFAULT (datetime('now'))
      )
    ''');

    // §7.12 — BIAK Settings (module toggles).
    await db.execute('''
      CREATE TABLE IF NOT EXISTS biak_settings (
        id                       TEXT PRIMARY KEY NOT NULL,
        business_id              TEXT NOT NULL UNIQUE REFERENCES businesses(id) ON DELETE CASCADE,
        default_inventory_method TEXT NOT NULL DEFAULT 'fifo' CHECK (default_inventory_method IN ('fifo', 'weighted_average', 'specific_id')),
        enable_tax               INTEGER NOT NULL DEFAULT 1,
        enable_barcode           INTEGER NOT NULL DEFAULT 0,
        enable_low_stock_alerts  INTEGER NOT NULL DEFAULT 1,
        pos_layout               TEXT NOT NULL DEFAULT 'grid',
        created_at               TEXT NOT NULL DEFAULT (datetime('now')),
        updated_at               TEXT NOT NULL DEFAULT (datetime('now'))
      )
    ''');

    // §7.11 — Document Settings (invoice/bill numbering).
    await db.execute('''
      CREATE TABLE IF NOT EXISTS document_settings (
        id                      TEXT PRIMARY KEY NOT NULL,
        business_id             TEXT NOT NULL UNIQUE REFERENCES businesses(id) ON DELETE CASCADE,
        invoice_prefix          TEXT NOT NULL DEFAULT 'INV-',
        invoice_start_number    INTEGER NOT NULL DEFAULT 1,
        bill_prefix             TEXT NOT NULL DEFAULT 'BILL-',
        sales_receipt_prefix    TEXT NOT NULL DEFAULT 'SR-',
        purchase_receipt_prefix TEXT NOT NULL DEFAULT 'PR-',
        sales_return_prefix     TEXT NOT NULL DEFAULT 'SRET-',
        purchase_return_prefix  TEXT NOT NULL DEFAULT 'PRET-',
        receipt_prefix          TEXT NOT NULL DEFAULT 'REC-',
        payment_voucher_prefix  TEXT NOT NULL DEFAULT 'PV-',
        default_invoice_terms   TEXT,
        default_invoice_notes   TEXT,
        default_due_days        INTEGER NOT NULL DEFAULT 30,
        created_at              TEXT NOT NULL DEFAULT (datetime('now')),
        updated_at              TEXT NOT NULL DEFAULT (datetime('now'))
      )
    ''');

    // Per-business template defaults.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS business_template_defaults (
        id            TEXT PRIMARY KEY NOT NULL,
        business_id   TEXT NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
        document_type TEXT NOT NULL,
        template_id   TEXT NOT NULL,
        created_at    TEXT NOT NULL DEFAULT (datetime('now')),
        updated_at    TEXT NOT NULL DEFAULT (datetime('now')),
        UNIQUE (business_id, document_type)
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_btd_business ON business_template_defaults(business_id)',
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // §7.13 — Audit Log
  // ═══════════════════════════════════════════════════════════════════

  static Future<void> _createAuditLogTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS audit_log (
        id          TEXT PRIMARY KEY NOT NULL,
        business_id TEXT NOT NULL REFERENCES businesses(id) ON DELETE CASCADE,
        action      TEXT NOT NULL,
        entity_type TEXT NOT NULL,
        entity_id   TEXT,
        old_value   TEXT,
        new_value   TEXT,
        timestamp   TEXT NOT NULL DEFAULT (datetime('now'))
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_audit_log_business ON audit_log(business_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_audit_log_entity ON audit_log(business_id, entity_type, entity_id)',
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // License & Schema Version (desktop-only)
  // ═══════════════════════════════════════════════════════════════════

  static Future<void> _createLicenseTable(Database db) async {
    // Stores license/trial metadata. Only one row.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS _license (
        id               INTEGER PRIMARY KEY DEFAULT 1,
        trial_start_date TEXT NOT NULL,
        license_key      TEXT,
        activation_token TEXT,
        hardware_fp      TEXT,
        activated_at     TEXT,
        last_seen_date   TEXT NOT NULL,
        CHECK (id = 1)
      )
    ''');
  }

  static Future<void> _createSchemaVersionTable(Database db) async {
    // Tracks the current schema version for migration purposes.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS _schema_version (
        id      INTEGER PRIMARY KEY DEFAULT 1,
        version INTEGER NOT NULL DEFAULT 1,
        CHECK (id = 1)
      )
    ''');

    // Insert the initial version.
    await db.execute(
      'INSERT OR IGNORE INTO _schema_version (id, version) VALUES (1, 1)',
    );
  }
}
