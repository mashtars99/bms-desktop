library;

import '../database/database.dart';
import '../database/type_converters.dart';
import 'package:decimal/decimal.dart';

class ReportService {
  ReportService(this._db);

  final DesktopDatabase _db;

  Future<Map<String, dynamic>> getIncomeStatement(String businessId, String startDate, String endDate) async {
    // Simple mock/query for P&L
    final rows = await _db.query('''
      SELECT transaction_type, SUM(total_amount) as amount 
      FROM transactions 
      WHERE business_id = ? AND date >= ? AND date <= ?
      GROUP BY transaction_type
    ''', [businessId, startDate, endDate]);
    
    Decimal revenue = Decimal.zero;
    Decimal cogs = Decimal.zero;
    Decimal expenses = Decimal.zero;
    
    Decimal saleOnCredit = Decimal.zero;
    Decimal saleOnCash = Decimal.zero;
    Decimal salesReturns = Decimal.zero;
    
    for (var r in rows) {
      final t = r['transaction_type'];
      final amt = Decimal.parse(r['amount'].toString());
      if (t == 'sale_on_credit') saleOnCredit += amt;
      if (t == 'sale_on_cash' || t == 'quick_sale') saleOnCash += amt;
      if (t == 'sale_return' || t == 'quick_sale_return') salesReturns += amt;
      if (t == 'expense') expenses += amt;
    }
    
    revenue = saleOnCredit + saleOnCash;
    final netRevenue = revenue - salesReturns;

    // Grouped expenses
    final expenseRows = await _db.query('''
      SELECT ec.name AS category_name, COALESCE(SUM(t.total_amount), 0) AS total
      FROM transactions t
      LEFT JOIN expense_category_transactions ect ON ect.transaction_id = t.id
      LEFT JOIN expense_categories ec ON ec.id = ect.expense_category_id
      WHERE t.business_id = ? AND t.date >= ? AND t.date <= ?
        AND t.transaction_type = 'expense'
      GROUP BY ec.name
      ORDER BY total DESC
    ''', [businessId, startDate, endDate]);

    final operatingExpensesList = expenseRows.map((r) => {
      'category': r['category_name'] ?? 'Uncategorized',
      'total': r['total'].toString(),
    }).toList();

    return {
      'sale_on_credit': saleOnCredit.toString(),
      'sale_on_cash': saleOnCash.toString(),
      'sales_returns': salesReturns.toString(),
      'net_revenue': netRevenue.toString(),
      'inventory_cogs': cogs.toString(),
      'non_inventory_purchases': '0.00',
      'purchase_returns': '0.00',
      'sale_return_cogs': '0.00',
      'gross_profit': (netRevenue - cogs).toString(),
      'operating_expenses': operatingExpensesList,
      'total_expenses': expenses.toString(),
      'net_operating_profit': (netRevenue - cogs - expenses).toString(),
    };
  }

  Future<List<Map<String, dynamic>>> getItemIncome(String businessId, String startDate, String endDate) async {
    return []; // Mock for now
  }

  Future<Map<String, dynamic>> getCashFlow(String businessId, String startDate, String endDate) async {
    return {
      'operating_cash_flow': '0.00',
      'investing_cash_flow': '0.00',
      'financing_cash_flow': '0.00',
      'net_cash_flow': '0.00',
    }; // Mock
  }

  Future<List<Map<String, dynamic>>> getExpenseSummary(String businessId, String startDate, String endDate) async {
    final rows = await _db.query('''
      SELECT ec.name as category_name, SUM(ect.total_amount) as total
      FROM expense_category_transactions ect
      JOIN expense_categories ec ON ec.id = ect.expense_category_id
      WHERE ect.business_id = ? AND ect.date >= ? AND ect.date <= ?
      GROUP BY ec.id
    ''', [businessId, startDate, endDate]);
    
    return rows.map((r) => {
      'category_name': r['category_name'],
      'amount': r['total'].toString(),
    }).toList();
  }

  Future<List<Map<String, dynamic>>> getInventoryValuation(String businessId) async {
    return []; // Mock
  }

  Future<Map<String, dynamic>> getStockMovements(String businessId, {String? startDate, String? endDate}) async {
    return {'items': []}; // Mock
  }

  Future<List<Map<String, dynamic>>> getReceivable(String businessId) async {
    final rows = await _db.query('''
      SELECT name, opening_balance as balance
      FROM parties
      WHERE business_id = ? AND opening_balance > 0
    ''', [businessId]);
    return rows.map((r) => {'party_name': r['name'], 'balance': r['balance'].toString()}).toList();
  }

  Future<List<Map<String, dynamic>>> getPayable(String businessId) async {
    final rows = await _db.query('''
      SELECT name, ABS(opening_balance) as balance
      FROM parties
      WHERE business_id = ? AND opening_balance < 0
    ''', [businessId]);
    return rows.map((r) => {'party_name': r['name'], 'balance': r['balance'].toString()}).toList();
  }

  Future<Map<String, dynamic>> getBalanceSheet(String businessId) async {
    return {
      'assets': {'total': '0.00'},
      'liabilities': {'total': '0.00'},
      'equity': {'total': '0.00'},
    };
  }
}
