/// Service locator — dependency injection via get_it.
///
/// Registers all singletons and services needed by the desktop app.
/// Call [setupServiceLocator] once during app initialization.
library;

import 'package:get_it/get_it.dart';

import '../database/database.dart';
import '../license/license_manager.dart';
import '../services/party_service.dart';
import '../services/item_service.dart';
import '../services/transaction_service.dart';
import '../services/cash_capital_service.dart';
import '../services/report_service.dart';
import '../services/bank_account_service.dart';
import '../services/expense_category_service.dart';
import '../services/project_service.dart';
import '../services/business_service.dart';
import '../services/document_settings_service.dart';
import '../services/settings_service.dart';
import '../services/data_service.dart';

/// Global service locator instance.
final sl = GetIt.instance;

/// Registers all services with the global [sl] service locator.
///
/// Must be called AFTER [DesktopDatabase.initialize] so the database
/// is ready before services are constructed.
void setupServiceLocator(DesktopDatabase db) {
  // ── Database ──────────────────────────────────────────────────
  sl.registerSingleton<DesktopDatabase>(db);

  // ── License ───────────────────────────────────────────────────
  sl.registerSingleton<LicenseManager>(LicenseManager(db));

  // ── Business services ─────────────────────────────────────────
  sl.registerLazySingleton<BusinessService>(() => BusinessService(db));
  sl.registerLazySingleton<SettingsService>(() => SettingsService(db));
  sl.registerLazySingleton<DocumentSettingsService>(
    () => DocumentSettingsService(db),
  );

  // ── BIAK services ─────────────────────────────────────────────
  sl.registerLazySingleton<PartyService>(() => PartyService(db));
  sl.registerLazySingleton<ItemService>(() => ItemService(db));
  sl.registerLazySingleton<TransactionService>(() => TransactionService(db));
  sl.registerLazySingleton<BankAccountService>(() => BankAccountService(db));
  sl.registerLazySingleton<ExpenseCategoryService>(
    () => ExpenseCategoryService(db),
  );
  sl.registerLazySingleton<ProjectService>(() => ProjectService(db));
  sl.registerLazySingleton<CashCapitalService>(() => CashCapitalService(db));
  sl.registerLazySingleton<ReportService>(() => ReportService(db));

  // ── Data / backup service ─────────────────────────────────────
  sl.registerLazySingleton<DataService>(() => DataService(db));
}
