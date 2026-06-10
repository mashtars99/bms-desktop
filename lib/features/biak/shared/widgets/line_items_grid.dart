import '../../../../core/models/item.dart';
import '../../../../core/utils/decimal_helpers.dart';
import '../../cubits/items_cubit.dart';
import '../dialogs/lot_picker_dialog.dart';
import 'field.dart';
import 'item_selection.dart';
import 'package:flutter/material.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

class LineItemGridController extends ChangeNotifier {
  List<LineItem> _lines;
  bool _discountShown;
  // Whether line-level discount is in percentage mode (true) or flat-amount mode (false).
  bool _lineDiscountIsPercent;
  // bool _taxShown;
  final bool Function(Item)? itemFilter;
  final bool isPurchase;

  /// True for sale-direction transactions (invoice, sale receipt, purchase return).
  /// Controls whether lot picker (select existing lot) or serial input (create lot) is shown.
  bool isSaleDirection;

  /// Whether the serial/lot number column is shown on purchase-direction transactions.
  /// Controlled by PurchaseSettings toggle.
  bool showSerialNumber;

  /// Reference to the items list for checking inventory method.
  /// Must be set by the parent form screen.
  List<Item> availableItems;

  LineItemGridController({
    List<LineItem>? lines,
    bool showDiscount = false,
    bool showTax = false,
    bool lineDiscountIsPercent = true,
    this.itemFilter,
    this.isPurchase = false,
    this.isSaleDirection = false,
    this.showSerialNumber = false,
    List<Item>? availableItems,
  }) : _lines = lines ?? [LineItem()],
       _discountShown = showDiscount,
       _lineDiscountIsPercent = lineDiscountIsPercent,
       availableItems = availableItems ?? [];
  // Tax disabled — always false until tax feature is implemented.
  //  _taxShown = false;

  bool get discountShown => _discountShown;
  set discountShown(bool val) {
    _discountShown = val;
    // Clear discount values when toggling visibility to avoid stale data.
    for (final l in _lines) {
      l.discountCtrl.text = "";
    }
    update();
  }

  bool get lineDiscountIsPercent => _lineDiscountIsPercent;
  set lineDiscountIsPercent(bool val) {
    _lineDiscountIsPercent = val;
    // Clear discount values when changing mode to avoid misinterpretation.
    for (final l in _lines) {
      l.discountCtrl.text = "";
    }
    update();
  }

  // bool get taxShown => _taxShown;
  // set taxShown(bool val) {
  //   _taxShown = val;
  //   for (final l in _lines) {
  //     l.taxCtrl.text = "";
  //   }
  //   update();
  // }

  List<LineItem> get lines => _lines;

  List<LineItem> get validLines {
    return _lines.where((l) => l.isValid).toList();
  }

  int get length => _lines.length;

  set selectedLineIndex(int index) {
    notifyListeners();
  }

  Decimal get subtotal {
    return _lines.fold(Decimal.parse("0"), (sum, item) => sum + item.lineTotal);
  }

  void _sort() {
    for (var i = 0; i < _lines.length; i++) {
      _lines[i].sortOrder = i;
    }
  }

  void addLine() {
    final line = LineItem(isPurchase: isPurchase);
    _lines.add(line);
    _sort();
    notifyListeners();
  }

  void removeLine(LineItem line) {
    _lines.remove(line);
    if (_lines.isEmpty) {
      _lines.add(LineItem());
    }
    _sort();
    notifyListeners();
  }

  void clearLines() {
    _lines = [LineItem()];
    notifyListeners();
  }

  void update() {
    notifyListeners();
  }

  /// Whether any line references a specific_id item — controls lot/serial column visibility.
  bool get hasSpecificIdItems => _lines.any(
    (l) =>
        l.itemId != null &&
        availableItems.any(
          (i) => i.id == l.itemId && i.inventoryMethod == 'specific_id',
        ),
  );

  /// Returns validation errors for specific_id lot selection (sale direction only).
  /// Call before saving sale-direction transactions.
  List<String> validateLots() {
    if (!isSaleDirection) return [];
    final errors = <String>[];
    for (final line in validLines) {
      if (line.itemId != null) {
        final matchingItems = availableItems.where((i) => i.id == line.itemId);
        if (matchingItems.isNotEmpty) {
          final item = matchingItems.first;
          if (item.inventoryMethod == 'specific_id' && line.lotId == null) {
            errors.add('"${item.name}" requires a lot to be selected');
          }
        }
      }
    }
    return errors;
  }
}

class LineItem {
  String? itemId;
  final TextEditingController descCtrl = TextEditingController();
  final TextEditingController qtyCtrl = TextEditingController(text: '1');
  final TextEditingController priceCtrl = TextEditingController();
  final TextEditingController taxCtrl = TextEditingController();
  final TextEditingController discountCtrl = TextEditingController();
  final TextEditingController amountCtrl = TextEditingController();
  int sortOrder = 0;
  final bool isPurchase;

  /// Selected lot UUID for specific_id items on sale-direction transactions.
  String? lotId;

  /// Display label for the selected lot (shown in the grid cell).
  String? lotLabel;

  /// Text controller for serial number input on purchase-direction transactions.
  final TextEditingController serialCtrl = TextEditingController();

  LineItem({
    this.itemId,
    String? desc,
    Decimal? qty,
    Decimal? price,
    Decimal? tax,
    Decimal? discount,
    Decimal? amount,
    int sortOrder = 0,
    this.isPurchase = false,
    this.lotId,
    this.lotLabel,
    String? serialNumber,
  }) {
    descCtrl.text = desc ?? "";
    qtyCtrl.text = qty?.toString() ?? "0";
    priceCtrl.text = price?.toString() ?? "0";
    taxCtrl.text = tax?.toString() ?? "0";
    discountCtrl.text = discount?.toString() ?? "0";
    if (serialNumber != null) serialCtrl.text = serialNumber;
    sortOrder = sortOrder;
  }

  Decimal get quantity => Decimal.tryParse(qtyCtrl.text) ?? Decimal.zero;
  Decimal get unitPrice => Decimal.tryParse(priceCtrl.text) ?? Decimal.zero;
  Decimal get taxRate => Decimal.tryParse(taxCtrl.text) ?? Decimal.zero;

  /// Raw value from the discount field — interpretation depends on mode.
  Decimal get discountRawValue =>
      Decimal.tryParse(discountCtrl.text) ?? Decimal.zero;

  /// Computed: subtotal before discount and tax.
  Decimal get subtotal => quantity * unitPrice;

  /// Computed: discount in absolute amount.
  /// In percent mode, discountCtrl holds a percentage.
  /// In amount mode, discountCtrl holds a flat amount directly.
  Decimal discountAmount({bool isPercent = true}) {
    if (isPercent) {
      return divideDecimal(subtotal * discountRawValue, Decimal.fromInt(100));
    } else {
      // Flat-amount mode: the raw value IS the discount amount.
      return discountRawValue;
    }
  }

  /// Computed: equivalent discount percentage (used for backend payload).
  /// In percent mode, returns the raw value directly.
  /// In amount mode, converts flat amount to equivalent percent.
  Decimal discountPercentForPayload({bool isPercent = true}) {
    if (isPercent) {
      return discountRawValue;
    } else {
      // Option A: convert flat amount → equivalent percent for backend.
      if (subtotal == Decimal.zero) return Decimal.zero;
      return divideDecimal(discountRawValue * Decimal.fromInt(100), subtotal);
    }
  }

  /// Computed: taxable amount after discount.
  Decimal taxableAmount({bool isPercentDiscount = true}) =>
      subtotal - discountAmount(isPercent: isPercentDiscount);

  /// Computed: tax in absolute amount.
  Decimal taxAmountComputed({bool isPercentDiscount = true}) => divideDecimal(
    taxableAmount(isPercentDiscount: isPercentDiscount) * taxRate,
    Decimal.fromInt(100),
  );

  /// Computed: final line total.
  Decimal lineTotalComputed({bool isPercentDiscount = true}) =>
      taxableAmount(isPercentDiscount: isPercentDiscount) +
      taxAmountComputed(isPercentDiscount: isPercentDiscount);

  /// Legacy getter — default to percent mode for backward compatibility.
  Decimal get lineTotal => lineTotalComputed(isPercentDiscount: true);

  bool get isValid =>
      itemId != null && quantity > Decimal.zero && unitPrice > Decimal.zero;

  void setItem(Item? item) {
    Decimal price;
    if (isPurchase) {
      price = item?.purchasePrice ?? Decimal.parse("1.00");
    } else {
      price = item?.salePrice ?? Decimal.parse("1.00");
    }
    itemId = item?.id;
    descCtrl.text = item?.saleDescription ?? "";
    qtyCtrl.text = Decimal.parse("1.00").toString();
    priceCtrl.text = price.toString();
    // Clear lot/serial state when item changes.
    lotId = null;
    lotLabel = null;
    serialCtrl.clear();
  }

  /// Serialise for backend POST payload.
  /// [isPercentDiscount] controls how the discount field is interpreted.
  /// Backend always receives discount_percent (Option A).
  Map<String, dynamic> toJsonWithMode({bool isPercentDiscount = true}) => {
    'item_id': itemId,
    'description': descCtrl.text,
    'quantity': quantity.toDouble(),
    'unit_price': unitPrice.toDouble(),
    'discount_percent': discountPercentForPayload(
      isPercent: isPercentDiscount,
    ).toString(),
    // Tax disabled — always 0 until tax feature is implemented.
    'tax_rate': '0.00',
    'sort_order': sortOrder,
    'unit_of_measure': "",
    // Lot selection for specific_id items (sale direction).
    if (lotId != null) 'lot_id': lotId,
    // Serial number for specific_id items (purchase direction).
    if (serialCtrl.text.trim().isNotEmpty)
      'serial_number': serialCtrl.text.trim(),
  };

  /// Legacy toJson — defaults to percent mode.
  Map<String, dynamic> toJson() => toJsonWithMode(isPercentDiscount: true);
}

const Color _qboBorder = Color(0xFFD4D7DC);

class LineItemsGrid extends StatefulWidget {
  const LineItemsGrid({this.controller, super.key});
  final LineItemGridController? controller;

  @override
  State<LineItemsGrid> createState() => _LineItemsGridState();
}

class _LineItemsGridState extends State<LineItemsGrid> {
  late final LineItemGridController _controller;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? LineItemGridController();
  }

  @override
  Widget build(BuildContext context) {
    if (_controller.itemFilter != null) {
      _controller.availableItems = context
          .read<ItemsCubit>()
          .items
          .where(_controller.itemFilter!)
          .toList();
    } else {
      _controller.availableItems = context.read<ItemsCubit>().items;
    }

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, child) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Column visibility is now controlled by the discount settings
            // dialog in the parent form screen. No inline toggle needed.
            ..._buildDesktopGrid(),
            // Tool Panel
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                    onPressed: () {
                      _controller.addLine();
                    },
                    child: const Text(
                      'Add lines',
                      style: TextStyle(
                        color: Color(0xFF393A3D),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                    onPressed: () {
                      _controller.clearLines();
                    },
                    child: const Text(
                      'Clear all lines',
                      style: TextStyle(
                        color: Color(0xFF393A3D),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// Builds the traditional desktop tabular grid.
  List<Widget> _buildDesktopGrid() {
    // Whether to show the lot/serial column.
    final showLotColumn =
        _controller.hasSpecificIdItems &&
        (_controller.isSaleDirection ||
            (!_controller.isSaleDirection && _controller.showSerialNumber));

    return [
      // Header
      Container(
        height: 30,
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: _qboBorder, width: 2)),
        ),
        child: Container(
          color: Colors.grey.shade100,
          child: Row(
            children: [
              Expanded(flex: 3, child: _gridHeaderCol("Item")),
              Expanded(flex: 4, child: _gridHeaderCol("Description")),
              Expanded(child: _gridHeaderCol("Quantity")),
              Expanded(child: _gridHeaderCol("Price")),
              if (_controller.discountShown)
                Expanded(
                  child: _gridHeaderCol(
                    _controller.lineDiscountIsPercent
                        ? 'Discount %'
                        : 'Discount',
                  ),
                ),
              // Lot/Serial column header — shown only when specific_id items are present.
              if (showLotColumn)
                Expanded(
                  flex: 2,
                  child: _gridHeaderCol(
                    _controller.isSaleDirection ? 'Lot' : 'Serial #',
                  ),
                ),
              Expanded(flex: 2, child: _gridHeaderCol("Amount")),
              Container(color: Colors.white, width: 50),
            ],
          ),
        ),
      ),
      // Body Rows
      ListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _controller.length,
        itemBuilder: (context, index) {
          final line = _controller.lines[index];
          return _LineItemRow(
            controller: _controller,
            line: line,
            discountShown: _controller.discountShown,
            lineDiscountIsPercent: _controller.lineDiscountIsPercent,
            showLotColumn: showLotColumn,
          );
        },
      ),
    ];
  }

  Widget _gridHeaderCol(String label) {
    return Container(
      padding: const EdgeInsets.only(left: 12, right: 12),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: Color(0xFF393A3D),
        ),
      ),
    );
  }
}

class _LineItemRow extends StatefulWidget {
  const _LineItemRow({
    required this.controller,
    required this.line,
    required this.discountShown,
    required this.lineDiscountIsPercent,
    this.showLotColumn = false,
  });
  final LineItemGridController controller;
  final LineItem line;
  final bool discountShown;

  /// Whether discount is in percent mode (true) or flat-amount mode (false).
  final bool lineDiscountIsPercent;

  /// Whether the lot/serial column is visible.
  final bool showLotColumn;

  @override
  State<_LineItemRow> createState() => __LineItemRowState();
}

class __LineItemRowState extends State<_LineItemRow> {
  final _currencyFmt = NumberFormat.currency(symbol: '', decimalDigits: 2);

  /// Whether the current line's item uses specific_id costing.
  bool get _isSpecificIdItem {
    if (widget.line.itemId == null) return false;
    final matches = widget.controller.availableItems.where(
      (i) => i.id == widget.line.itemId,
    );
    return matches.isNotEmpty && matches.first.inventoryMethod == 'specific_id';
  }

  /// Opens the lot picker dialog for sale-direction specific_id items.
  Future<void> _pickLot() async {
    if (widget.line.itemId == null) return;
    final item = widget.controller.availableItems.firstWhere(
      (i) => i.id == widget.line.itemId,
    );
    final lot = await LotPickerDialog.show(
      context,
      businessId: item.businessId,
      itemId: item.id,
      itemName: item.name,
      currentLotId: widget.line.lotId,
    );
    if (lot != null) {
      setState(() {
        widget.line.lotId = lot.id;
        widget.line.lotLabel =
            lot.serialNumber ?? lot.lotNumber ?? lot.id.substring(0, 8);
      });
      widget.controller.update();
    }
  }

  @override
  Widget build(BuildContext context) {
    final line = widget.line;
    // Compute line total using the current discount mode.
    final total = line.lineTotalComputed(
      isPercentDiscount: widget.lineDiscountIsPercent,
    );
    line.amountCtrl.text = _currencyFmt.format(total.toDouble());
    return Row(
      children: [
        // Item Dropdown
        Expanded(
          flex: 3,
          child: ItemSelection(
            initialItemId: line.itemId,
            itemFilter: widget.controller.itemFilter,
            onChanged: (item) {
              setState(() {
                line.setItem(item);
              });
              // Notify controller so the grid header can show/hide the lot column
              // when a specific_id item is selected or deselected.
              widget.controller.update();
            },
          ),
        ),
        // Description
        _gridInputCell(flex: 4, line.descCtrl, placeholder: "description"),
        // QTY
        _gridInputCell(line.qtyCtrl, isNumeric: true),
        // RATE
        _gridInputCell(line.priceCtrl, isNumeric: true),

        // TODO: Tax disabled — uncomment when tax feature is implemented.
        // if (widget.taxShown) _gridInputCell(line.taxCtrl, isNumeric: true),

        // discount
        if (widget.discountShown)
          _gridInputCell(line.discountCtrl, isNumeric: true),

        // Lot/Serial column — shown only when specific_id items are present.
        if (widget.showLotColumn)
          Expanded(
            flex: 2,
            child: _isSpecificIdItem
                ? (widget.controller.isSaleDirection
                      // Sale direction: lot picker button.
                      ? InkWell(
                          onTap: _pickLot,
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: line.lotId == null
                                    ? Colors.orange.shade300
                                    : const Color(0xFFD4D7DC),
                              ),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    line.lotLabel ?? 'Select lot',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: line.lotId == null
                                          ? Colors.orange.shade700
                                          : const Color(0xFF393A3D),
                                      fontWeight: line.lotId == null
                                          ? FontWeight.w500
                                          : FontWeight.normal,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Icon(
                                  Icons.arrow_drop_down,
                                  size: 18,
                                  color: line.lotId == null
                                      ? Colors.orange.shade700
                                      : const Color(0xFF6B6C72),
                                ),
                              ],
                            ),
                          ),
                        )
                      // Purchase direction: serial number text field.
                      : Field(
                          controller: line.serialCtrl,
                          placeholder: 'serial #',
                          maxLines: 1,
                          onChanged: (_) {
                            widget.controller.update();
                            setState(() {});
                          },
                        ))
                // Non-specific_id item: show placeholder dash.
                : const Center(
                    child: Text(
                      '—',
                      style: TextStyle(color: Color(0xFF6B6C72), fontSize: 13),
                    ),
                  ),
          ),

        _gridInputCell(
          flex: 2,
          line.amountCtrl,
          readOnly: true,
          isNumeric: true,
        ),

        // DELETE
        SizedBox(
          width: 50,
          child: IconButton(
            icon: const Icon(Icons.delete_outline, color: Color(0xFF6B6C72)),
            onPressed: () {
              widget.controller.removeLine(line);
            },
          ),
        ),
      ],
    );
  }

  Widget _gridInputCell(
    TextEditingController ctrl, {
    int flex = 1,
    bool isNumeric = false,
    bool readOnly = false,
    String placeholder = "",
  }) {
    return Expanded(
      flex: flex,
      child: Field(
        controller: ctrl,
        readOnly: readOnly,
        placeholder: placeholder,
        onChanged: readOnly
            ? null
            : (_) {
                widget.controller.update();
                setState(() {});
              },
        textAlign: isNumeric ? TextAlign.right : TextAlign.left,
      ),
    );
  }
}
