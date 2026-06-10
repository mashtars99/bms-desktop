import 'dart:typed_data';
import 'package:csv/csv.dart';
import 'package:file_saver/file_saver.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:intl/intl.dart';

class ReportExportService {
  ReportExportService._();

  static String _f(dynamic v) {
    if (v == null) return '0.00';
    final val = v is num ? v : double.tryParse(v.toString());
    if (val == null) return v.toString();
    return NumberFormat('#,##0.00').format(val);
  }

  static String _formatType(String type) => type
      .replaceAll('_', ' ')
      .replaceFirstMapped(RegExp(r'^[a-z]'), (m) => m.group(0)!.toUpperCase());

  // ── CSV Export ────────────────────────────────────────────────────────────

  static Future<void> exportCsv(
    String reportKey,
    String title,
    dynamic data,
  ) async {
    List<List<dynamic>> rows = [];

    switch (reportKey) {
      case 'income_statement':
        final d = data as Map<String, dynamic>;
        final expenses = (d['operating_expenses'] as List? ?? [])
            .cast<Map<String, dynamic>>();
        rows = [
          ['Revenue'],
          ['Sale on Credit', _f(d['sale_on_credit'])],
          ['Sale on Cash', _f(d['sale_on_cash'])],
          ['Less: Sales Returns', _f(d['sales_returns']) == '0.00' ? '0.00' : '-${_f(d['sales_returns'])}'],
          ['Net Revenue', _f(d['net_revenue'])],
          [],
          ['Cost of Goods Sold'],
          ['Inventory COGS', _f(d['inventory_cogs'])],
          ['Non-Inventory Purchases', _f(d['non_inventory_purchases'])],
          ['Less: Purchase Returns', _f(d['purchase_returns']) == '0.00' ? '0.00' : '-${_f(d['purchase_returns'])}'],
          ['Gross Profit', _f(d['gross_profit'])],
          [],
          ['Operating Expenses'],
          ...expenses.map(
            (e) => [
              e['category']?.toString() ?? 'Uncategorized',
              _f(e['total']),
            ],
          ),
          ['Total Expenses', _f(d['total_expenses'])],
          [],
          ['Net Operating Profit', _f(d['net_operating_profit'])],
        ];
        break;

      case 'balance_sheet':
        final d = data as Map<String, dynamic>;
        rows = [
          ['Balance Sheet'],
          [],
          ['Assets'],
          ['Cash', _f(d['cash'])],
          ['Bank', _f(d['bank'])],
          ['Inventory', _f(d['inventory'])],
          ['Accounts Receivable', _f(d['receivables'])],
          ['Total Assets', _f(d['total_assets'])],
          [],
          ['Liabilities'],
          ['Accounts Payable', _f(d['payables'])],
          ['Total Liabilities', _f(d['total_liabilities'])],
          [],
          ['Net Worth', _f(d['net_worth'])],
        ];
        break;

      case 'cash_flow':
        final d = data as Map<String, dynamic>;
        rows = [
          ['Cash Flow Summary'],
          ['Opening Balance', _f(d['opening_balance'])],
          ['Total Cash In', _f(d['total_cash_in'])],
          ['Total Cash Out', '-${_f(d['total_cash_out'])}'],
          ['Closing Balance', _f(d['closing_balance'])],
        ];
        break;

      case 'item_income':
        rows.add([
          'Item',
          'Units Sold',
          'Revenue',
          'COGS',
          'Gross Profit',
          'Margin %',
        ]);
        for (final r in (data as List).cast<Map<String, dynamic>>()) {
          rows.add([
            r['item_name']?.toString() ?? '',
            _f(r['units_sold']),
            _f(r['revenue']),
            _f(r['cogs']),
            _f(r['gross_profit']),
            '${_f(r['margin_percent'])}%',
          ]);
        }
        break;

      case 'expense_summary':
        rows.add(['Category', 'Total Amount']);
        for (final r in (data as List).cast<Map<String, dynamic>>()) {
          rows.add([
            r['category_name']?.toString() ?? 'Uncategorized',
            _f(r['total']),
          ]);
        }
        break;

      case 'inventory_valuation':
        rows.add(['Code', 'Name', 'Qty', 'Avg Cost', 'Value']);
        double totalSum = 0;
        for (final r in (data as List).cast<Map<String, dynamic>>()) {
          totalSum += double.tryParse(r['total_value']?.toString() ?? '0') ?? 0;
          rows.add([
            r['barcode']?.toString() ?? '',
            r['name']?.toString() ?? '',
            _f(r['quantity']),
            _f(r['average_cost']),
            _f(r['total_value']),
          ]);
        }
        if (data.isNotEmpty) {
          rows.add(['', 'Total', '', '', _f(totalSum)]);
        }
        break;

      case 'stock_movements':
        rows.add([
          'Date',
          'Item',
          'Type',
          'Qty In',
          'Qty Out',
          'Unit Cost',
          'Running Qty',
        ]);
        for (final r in (data as List).cast<Map<String, dynamic>>()) {
          rows.add([
            r['date']?.toString() ?? '',
            r['item_name']?.toString() ?? '',
            _formatType(r['movement_type']?.toString() ?? ''),
            _f(r['quantity_in']),
            _f(r['quantity_out']),
            _f(r['unit_cost']),
            _f(r['running_quantity']),
          ]);
        }
        break;

      case 'receivable':
      case 'payable':
        rows.add([
          reportKey == 'receivable' ? 'Customer' : 'Vendor',
          'Total Balance',
        ]);
        double sum = 0;
        for (final r in (data as List).cast<Map<String, dynamic>>()) {
          sum += double.tryParse(r['total']?.toString() ?? '0') ?? 0;
          rows.add([
            r['party_name']?.toString() ?? '',
            _f(r['total']),
          ]);
        }
        if (data.isNotEmpty) {
          rows.add(['Total', _f(sum)]);
        }
        break;

      case 'customer_statement':
      case 'vendor_statement':
      case 'customer_statement_project':
      case 'vendor_statement_project':
        final isProject = reportKey.endsWith('_project');
        
        final headerRow = [
          'Date',
          'Transaction #',
          'Description',
        ];
        if (!isProject) headerRow.add('Project');
        headerRow.addAll(['Debit', 'Credit', 'Balance']);
        rows.add(headerRow);

        for (final r in (data as List).cast<Map<String, dynamic>>()) {
          final row = [
            r['date']?.toString() ?? '',
            r['transaction_number']?.toString() ?? '',
            r['description']?.toString() ?? '',
          ];
          if (!isProject) {
            row.add(r['project_name']?.toString() ?? '');
          }
          row.addAll([
            _f(r['debit']),
            _f(r['credit']),
            _f(r['balance']),
          ]);
          rows.add(row);
        }
        break;
    }

    final csv = const CsvEncoder().convert(rows);
    final bytes = Uint8List.fromList(csv.codeUnits);
    final filename =
        '${reportKey}_${DateTime.now().millisecondsSinceEpoch}.csv';

    await FileSaver.instance.saveFile(
      name: filename,
      bytes: bytes,
      mimeType: MimeType.csv,
    );
  }

  // ── PDF Export ────────────────────────────────────────────────────────────

  static Future<void> exportPdf(
    String reportKey,
    String title,
    dynamic data,
    String businessName,
  ) async {
    final doc = pw.Document();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (context) => [
          _buildHeader(title, businessName),
          pw.SizedBox(height: 20),
          _buildPdfContent(reportKey, data),
        ],
      ),
    );

    final bytes = await doc.save();
    final filename =
        '${reportKey}_${DateTime.now().millisecondsSinceEpoch}.pdf';

    await FileSaver.instance.saveFile(
      name: filename,
      bytes: bytes,
      mimeType: MimeType.pdf,
    );
  }

  static pw.Widget _buildHeader(String title, String businessName) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          businessName,
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          title,
          style: pw.TextStyle(
            fontSize: 24,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.grey800,
          ),
        ),
        pw.SizedBox(height: 8),
        pw.Divider(),
      ],
    );
  }

  static pw.Widget _buildPdfContent(String key, dynamic data) {
    switch (key) {
      case 'income_statement':
        final d = data as Map<String, dynamic>;
        final expenses = (d['operating_expenses'] as List? ?? [])
            .cast<Map<String, dynamic>>();
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _pdfSectionTitle('Revenue'),
            _pdfLineItem('Sale on Credit', _f(d['sale_on_credit'])),
            _pdfLineItem('Sale on Cash', _f(d['sale_on_cash'])),
            _pdfLineItem(
              'Less: Sales Returns',
              _f(d['sales_returns']) == '0.00' ? '0.00' : '(${_f(d['sales_returns'])})',
            ),
            pw.Divider(),
            _pdfLineItem('Net Revenue', _f(d['net_revenue']), bold: true),
            pw.SizedBox(height: 16),
            _pdfSectionTitle('Cost of Goods Sold'),
            _pdfLineItem('Inventory COGS', _f(d['inventory_cogs'])),
            _pdfLineItem(
              'Non-Inventory Purchases',
              _f(d['non_inventory_purchases']),
            ),
            _pdfLineItem(
              'Less: Purchase Returns',
              _f(d['purchase_returns']) == '0.00' ? '0.00' : '(${_f(d['purchase_returns'])})',
            ),
            pw.Divider(),
            _pdfLineItem('Gross Profit', _f(d['gross_profit']), bold: true),
            pw.SizedBox(height: 16),
            _pdfSectionTitle('Operating Expenses'),
            ...expenses.map(
              (e) => _pdfLineItem(
                e['category']?.toString() ?? 'Uncategorized',
                _f(e['total']),
              ),
            ),
            pw.Divider(),
            _pdfLineItem('Total Expenses', _f(d['total_expenses']), bold: true),
            pw.SizedBox(height: 16),
            pw.Divider(thickness: 2),
            _pdfLineItem(
              'Net Operating Profit',
              _f(d['net_operating_profit']),
              bold: true,
              highlight: true,
            ),
          ],
        );

      case 'balance_sheet':
        final d = data as Map<String, dynamic>;
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _pdfSectionTitle('Assets'),
            _pdfLineItem('Cash', _f(d['cash'])),
            _pdfLineItem('Bank', _f(d['bank'])),
            _pdfLineItem('Inventory', _f(d['inventory'])),
            _pdfLineItem('Accounts Receivable', _f(d['receivables'])),
            pw.Divider(),
            _pdfLineItem('Total Assets', _f(d['total_assets']), bold: true),
            pw.SizedBox(height: 16),
            _pdfSectionTitle('Liabilities'),
            _pdfLineItem('Accounts Payable', _f(d['payables'])),
            pw.Divider(),
            _pdfLineItem('Total Liabilities', _f(d['total_liabilities']), bold: true),
            pw.SizedBox(height: 16),
            pw.Divider(thickness: 2),
            _pdfLineItem(
              'Net Worth',
              _f(d['net_worth']),
              bold: true,
              highlight: true,
            ),
          ],
        );

      case 'cash_flow':
        final d = data as Map<String, dynamic>;
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _pdfSectionTitle('Cash Flow Summary'),
            _pdfLineItem('Opening Balance', _f(d['opening_balance'])),
            _pdfLineItem('Total Cash In', _f(d['total_cash_in'])),
            _pdfLineItem('Total Cash Out', '(${_f(d['total_cash_out'])})'),
            pw.Divider(thickness: 2),
            _pdfLineItem(
              'Closing Balance',
              _f(d['closing_balance']),
              bold: true,
              highlight: true,
            ),
          ],
        );

      case 'item_income':
        final rows = (data as List).cast<Map<String, dynamic>>();
        return _buildPdfTable(
          ['Item', 'Units Sold', 'Revenue', 'COGS', 'Gross Profit', 'Margin %'],
          rows
              .map(
                (r) => [
                  r['item_name']?.toString() ?? '',
                  _f(r['units_sold']),
                  _f(r['revenue']),
                  _f(r['cogs']),
                  _f(r['gross_profit']),
                  '${_f(r['margin_percent'])}%',
                ],
              )
              .toList(),
        );

      case 'expense_summary':
        final rows = (data as List).cast<Map<String, dynamic>>();
        return _buildPdfTable(
          ['Category', 'Total Amount'],
          rows
              .map(
                (r) => [
                  r['category_name']?.toString() ?? 'Uncategorized',
                  _f(r['total']),
                ],
              )
              .toList(),
        );

      case 'inventory_valuation':
        final rows = (data as List).cast<Map<String, dynamic>>();
        double totalSum = 0;
        final tableData = rows.map((r) {
          totalSum += double.tryParse(r['total_value']?.toString() ?? '0') ?? 0;
          return [
            r['barcode']?.toString() ?? '',
            r['name']?.toString() ?? '',
            _f(r['quantity']),
            _f(r['average_cost']),
            _f(r['total_value']),
          ];
        }).toList();

        if (rows.isNotEmpty) {
          tableData.add(['', 'Total', '', '', _f(totalSum)]);
        }

        return _buildPdfTable(
          ['Code', 'Name', 'Qty', 'Avg Cost', 'Value'],
          tableData,
        );

      case 'stock_movements':
        final rows = (data as List).cast<Map<String, dynamic>>();
        return _buildPdfTable(
          [
            'Date',
            'Item',
            'Type',
            'Qty In',
            'Qty Out',
            'Unit Cost',
            'Running Qty',
          ],
          rows
              .map(
                (r) => [
                  r['date']?.toString() ?? '',
                  r['item_name']?.toString() ?? '',
                  _formatType(r['movement_type']?.toString() ?? ''),
                  _f(r['quantity_in']),
                  _f(r['quantity_out']),
                  _f(r['unit_cost']),
                  _f(r['running_quantity']),
                ],
              )
              .toList(),
        );

      case 'receivable':
      case 'payable':
        final rows = (data as List).cast<Map<String, dynamic>>();
        double sum = 0;
        final tableData = rows.map((r) {
          sum += double.tryParse(r['total']?.toString() ?? '0') ?? 0;
          return [
            r['party_name']?.toString() ?? '',
            _f(r['total']),
          ];
        }).toList();
        
        if (rows.isNotEmpty) {
          tableData.add(['Total', _f(sum)]);
        }

        return _buildPdfTable(
          [key == 'receivable' ? 'Customer' : 'Vendor', 'Total Balance'],
          tableData,
        );

      case 'customer_statement':
      case 'vendor_statement':
      case 'customer_statement_project':
      case 'vendor_statement_project':
        final isProject = key.endsWith('_project');
        final rows = (data as List).cast<Map<String, dynamic>>();
        
        String? projectNameHeader;
        if (isProject && rows.isNotEmpty) {
          for (final r in rows) {
            if (r['project_name'] != null && r['project_name'].toString().isNotEmpty) {
              projectNameHeader = r['project_name'].toString();
              break;
            }
          }
        }

        final headers = [
          'Date',
          'Transaction #',
          'Description',
        ];
        if (!isProject) headers.add('Project');
        headers.addAll(['Debit', 'Credit', 'Balance']);

        final table = _buildPdfTable(
          headers,
          rows.map((r) {
            final row = [
              r['date']?.toString() ?? '',
              r['transaction_number']?.toString() ?? '',
              r['description']?.toString() ?? '',
            ];
            if (!isProject) {
              row.add(r['project_name']?.toString() ?? '');
            }
            row.addAll([
              _f(r['debit']),
              _f(r['credit']),
              _f(r['balance']),
            ]);
            return row;
          }).toList(),
        );

        if (projectNameHeader != null) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 12),
                child: pw.Text(
                  'Project: $projectNameHeader',
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.blue800,
                  ),
                ),
              ),
              table,
            ],
          );
        }
        return table;

      default:
        return pw.Text('Unsupported report type');
    }
  }

  static pw.Widget _pdfSectionTitle(String t) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 8),
    child: pw.Text(
      t,
      style: pw.TextStyle(
        fontSize: 14,
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.blue800,
      ),
    ),
  );

  static pw.Widget _pdfLineItem(
    String label,
    String value, {
    bool bold = false,
    bool highlight = false,
  }) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 4),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(
            fontWeight: bold ? pw.FontWeight.bold : null,
            color: highlight ? PdfColors.blue800 : null,
          ),
        ),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontWeight: bold ? pw.FontWeight.bold : null,
            fontSize: highlight ? 16 : 12,
            color: highlight ? PdfColors.blue800 : null,
          ),
        ),
      ],
    ),
  );

  static pw.Widget _buildPdfTable(
    List<String> headers,
    List<List<String>> data,
  ) {
    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: data,
      border: pw.TableBorder.all(color: PdfColors.grey300),
      headerStyle: pw.TextStyle(
        fontWeight: pw.FontWeight.bold,
        fontSize: 10,
        color: PdfColors.white,
      ),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey800),
      cellStyle: const pw.TextStyle(fontSize: 10),
      cellPadding: const pw.EdgeInsets.all(6),
    );
  }
}
