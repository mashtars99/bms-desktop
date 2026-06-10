import 'package:flutter/material.dart';
import 'package:data_table_2/data_table_2.dart';
import '../../../../core/theme/app_colors.dart';

class StyledPaginatedDataTable extends StatelessWidget {
  const StyledPaginatedDataTable({
    super.key,
    required this.columns,
    required this.source,
    this.minWidth,
    this.empty,
    this.rowsPerPage = 20,
    this.sortColumnIndex,
    this.sortAscending = true,
    this.wrapInCard = false,
    this.backgroundColor,
  });

  final List<DataColumn> columns;
  final DataTableSource source;
  final double? minWidth;
  final Widget? empty;
  final int rowsPerPage;
  final int? sortColumnIndex;
  final bool sortAscending;
  final bool wrapInCard;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final bgColor = backgroundColor ?? Colors.white;
    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(
          cardColor: bgColor,
          dividerColor: AppColors.borderLight,
          dataTableTheme: DataTableThemeData(
            dataRowColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.hovered)) {
                return AppColors.bgHover;
              }
              return Colors.transparent;
            }),
          ),
        ),
        child: PaginatedDataTable2(
          minWidth: minWidth,
          wrapInCard: false,
          showCheckboxColumn: false,
          rowsPerPage: rowsPerPage,
          empty: empty,
          columns: columns,
          source: source,
          sortColumnIndex: sortColumnIndex,
          sortAscending: sortAscending,
          headingRowColor: WidgetStatePropertyAll(backgroundColor ?? AppColors.bgElevated),
          headingTextStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
          border: TableBorder(
            horizontalInside: BorderSide(color: AppColors.borderLight, width: 1),
          ),
        ),
      ),
    );
  }
}
