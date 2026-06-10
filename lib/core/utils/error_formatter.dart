class ErrorFormatter {
  static String format(dynamic error, String context) {
    final msg = error.toString();
    if (msg.contains('UNIQUE constraint failed')) {
      if (msg.contains('items.sku')) {
        return 'An item with this SKU already exists.';
      }
      if (msg.contains('items.barcode')) {
        return 'An item with this Barcode already exists.';
      }
      return 'A record with this unique identifier already exists.';
    }
    return '$context: $error';
  }

  static String message(dynamic error) {
    return error.toString();
  }
}
