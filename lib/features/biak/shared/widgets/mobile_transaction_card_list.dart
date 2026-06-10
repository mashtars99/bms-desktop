import 'package:flutter/material.dart';
import 'package:decimal/decimal.dart';

enum MobileCardVariant { standard, compact }

class MobileTransactionEntry {
  final String id;
  final DateTime date;
  final String transactionNumber;
  final String transactionType;
  final Decimal amount;
  final Decimal? balance;
  final String? partyName;

  MobileTransactionEntry({
    required this.id,
    required this.date,
    required this.transactionNumber,
    required this.transactionType,
    required this.amount,
    this.balance,
    this.partyName,
  });

  factory MobileTransactionEntry.fromStatementRow(Map<String, dynamic> row) {
    return MobileTransactionEntry(
      id: row['id'].toString(),
      date: DateTime.parse(row['date'].toString()),
      transactionNumber: row['transaction_number'].toString(),
      transactionType: row['transaction_type'].toString(),
      amount: Decimal.parse(row['debit']?.toString() ?? '0'),
    );
  }

  factory MobileTransactionEntry.fromCashRow(Map<String, dynamic> row) {
    return MobileTransactionEntry(
      id: row['id'].toString(),
      date: DateTime.parse(row['date'].toString()),
      transactionNumber: row['transaction_number'].toString(),
      transactionType: row['transaction_type'].toString(),
      amount: Decimal.parse(row['amount']?.toString() ?? '0'),
    );
  }
}

class MobileTransactionCardList extends StatelessWidget {
  final List<MobileTransactionEntry> entries;
  final String businessId;
  final VoidCallback onDeleted;
  final MobileCardVariant variant;

  const MobileTransactionCardList({
    super.key,
    required this.entries,
    required this.businessId,
    required this.onDeleted,
    this.variant = MobileCardVariant.standard,
  });

  @override
  Widget build(BuildContext context) {
    return const Center(child: Text("Desktop Mode"));
  }
}
