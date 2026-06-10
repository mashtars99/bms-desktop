/// Shared utilities for Decimal conversion.
///
/// Centralises the JSON → Decimal parsing that was previously duplicated
/// as `_toDouble` in every model file. All monetary values in the app
/// MUST use [Decimal] (from `package:decimal`) — never raw `double`.
library;

import 'package:decimal/decimal.dart';

/// Safely converts a dynamic JSON value (int, double, String, null)
/// to a [Decimal]. Returns [Decimal.zero] if the value is null or
/// cannot be parsed.
Decimal toDecimal(dynamic value) {
  if (value == null) return Decimal.zero;
  if (value is String) return Decimal.tryParse(value) ?? Decimal.zero;
  if (value is int) return Decimal.fromInt(value);
  if (value is double) return Decimal.parse(value.toStringAsFixed(10));
  return Decimal.zero;
}

/// Formats a [Decimal] to a fixed-point string for display.
/// Defaults to 2 decimal places.
String formatDecimal(Decimal value, {int decimals = 2}) {
  return value.toStringAsFixed(decimals);
}

/// Rounds a [Decimal] to [places] decimal places.
/// Uses toStringAsFixed → parse approach since Decimal division
/// returns Rational which is not directly assignable to Decimal.
Decimal roundDecimal(Decimal value, {int places = 2}) {
  return Decimal.parse(value.toStringAsFixed(places));
}

/// Safely divides two Decimals, returning a Decimal rounded to [places].
/// Avoids the Rational return type from Decimal's `/` operator.
Decimal divideDecimal(Decimal a, Decimal b, {int places = 2}) {
  if (b == Decimal.zero) return Decimal.zero;
  return Decimal.parse((a / b).toDecimal().toStringAsFixed(places));
}
