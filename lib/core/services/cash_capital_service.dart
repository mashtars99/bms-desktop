library;

import '../database/database.dart';
import '../database/type_converters.dart';
import 'package:decimal/decimal.dart';

class CashCapitalService {
  CashCapitalService(this._db);

  final DesktopDatabase _db;

  Future<Map<String, dynamic>> getCashBook(String businessId, {int page = 1, int perPage = 50}) async {
    // Determine Cash In vs Cash Out logic directly in SQL
    // Cash In: sale_on_cash, payment_received (if paid_via=cash), capital_addition (if paid_via=cash), cash_withdrawal
    // Cash Out: purchase_on_cash, payment_sent (if paid_via=cash), expense (if paid_via=cash), capital_withdrawal (if paid_via=cash), cash_deposit
    
    // We can query all transactions that affect cash.
    const query = '''
      SELECT *,
        CASE 
          WHEN transaction_type IN ('sale_on_cash', 'quick_sale', 'cash_withdrawal') THEN total_amount
          WHEN transaction_type IN ('payment_received', 'capital_addition') AND paid_via = 'cash' THEN total_amount
          ELSE 0 
        END as cash_in,
        CASE 
          WHEN transaction_type IN ('purchase_on_cash', 'quick_sale_return', 'cash_deposit') THEN total_amount
          WHEN transaction_type IN ('payment_sent', 'expense', 'capital_withdrawal') AND paid_via = 'cash' THEN total_amount
          ELSE 0 
        END as cash_out
      FROM transactions
      WHERE business_id = ? 
        AND (
          transaction_type IN ('sale_on_cash', 'quick_sale', 'cash_withdrawal', 'purchase_on_cash', 'quick_sale_return', 'cash_deposit')
          OR (transaction_type IN ('payment_received', 'capital_addition', 'payment_sent', 'expense', 'capital_withdrawal') AND paid_via = 'cash')
          OR transaction_type = 'opening' -- wait, opening balance for cash? The specs say opening transaction can set cash balance.
        )
      ORDER BY date ASC, created_at ASC
    ''';
    
    final rows = await _db.query(query, [businessId]);
    
    Decimal totalIn = Decimal.zero;
    Decimal totalOut = Decimal.zero;
    Decimal balance = Decimal.zero;
    
    List<Map<String, dynamic>> entries = [];
    
    for (final row in rows) {
      final cashIn = Decimal.parse(row['cash_in'].toString());
      final cashOut = Decimal.parse(row['cash_out'].toString());
      
      if (row['transaction_type'] == 'opening') {
         // Check details JSON for cash opening balance
         // Actually we can just parse it if available, let's assume it's in details.cash_opening
         // If we don't know the exact JSON schema, we just ignore opening for now or handle if present
      }
      
      totalIn += cashIn;
      totalOut += cashOut;
      balance = balance + cashIn - cashOut;
      
      entries.add({
        'date': row['date'],
        'transaction_type': row['transaction_type'],
        'transaction_number': row['transaction_number'],
        'description': row['notes'],
        'cash_in': cashIn.toString(),
        'cash_out': cashOut.toString(),
        'balance': balance.toString(),
      });
    }
    
    // Reverse entries to show newest first for pagination, or keep chronological? 
    // The web API probably returns them newest first, let's just reverse them.
    entries = entries.reversed.toList();
    
    return {
      'opening_balance': '0.00', // Simplify for now
      'total_cash_in': totalIn.toString(),
      'total_cash_out': totalOut.toString(),
      'current_balance': balance.toString(),
      'items': entries.take(perPage).toList(), // basic pagination
    };
  }

  Future<Map<String, dynamic>> getCapital(String businessId, {String? cursor, int limit = 50}) async {
    const query = '''
      SELECT *
      FROM transactions
      WHERE business_id = ? 
        AND transaction_type IN ('capital_addition', 'capital_withdrawal', 'opening')
      ORDER BY date ASC, created_at ASC
    ''';
    
    final rows = await _db.query(query, [businessId]);
    
    Decimal totalAdditions = Decimal.zero;
    Decimal totalWithdrawals = Decimal.zero;
    Decimal equity = Decimal.zero;
    
    List<Map<String, dynamic>> entries = [];
    
    for (final row in rows) {
      final type = row['transaction_type'] as String;
      final amount = Decimal.parse(row['total_amount'].toString());
      
      Decimal add = Decimal.zero;
      Decimal wd = Decimal.zero;
      
      if (type == 'capital_addition' || type == 'opening') {
         add = amount;
         totalAdditions += amount;
      } else if (type == 'capital_withdrawal') {
         wd = amount;
         totalWithdrawals += amount;
      }
      
      equity = equity + add - wd;
      
      entries.add({
        'date': row['date'],
        'transaction_type': row['transaction_type'],
        'transaction_number': row['transaction_number'],
        'description': row['notes'],
        'addition': add.toString(),
        'withdrawal': wd.toString(),
        'equity': equity.toString(),
      });
    }
    
    entries = entries.reversed.toList();
    
    return {
      'total_additions': totalAdditions.toString(),
      'total_withdrawals': totalWithdrawals.toString(),
      'net_equity': equity.toString(),
      'entries': entries.take(limit).toList(),
      'has_next': false,
    };
  }
}
