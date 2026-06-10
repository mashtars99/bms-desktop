/// Type converters for SQLite ↔ Dart type mapping.
///
/// SQLite stores everything as TEXT for precision-sensitive types (UUID,
/// Decimal, DateTime). These helpers convert between SQLite TEXT storage
/// and Dart typed values.
library;

import 'dart:convert';

import 'package:decimal/decimal.dart';

// ── Decimal Conversion ──────────────────────────────────────────────

/// Converts a SQLite TEXT decimal string to a Dart [Decimal].
/// Returns [Decimal.zero] if the value is null or unparseable.
Decimal decimalFromSql(dynamic value) {
  if (value == null) return Decimal.zero;
  if (value is String) return Decimal.tryParse(value) ?? Decimal.zero;
  if (value is int) return Decimal.fromInt(value);
  if (value is double) return Decimal.parse(value.toStringAsFixed(10));
  return Decimal.zero;
}

/// Converts a Dart [Decimal] to a string for SQLite storage.
String decimalToSql(Decimal value) => value.toString();

/// Converts a nullable [Decimal] to a nullable string for SQLite storage.
String? nullableDecimalToSql(Decimal? value) => value?.toString();

// ── DateTime Conversion ─────────────────────────────────────────────

/// Converts a SQLite TEXT ISO 8601 string to a Dart [DateTime].
/// Returns null if the value is null.
DateTime? dateTimeFromSql(dynamic value) {
  if (value == null) return null;
  return DateTime.parse(value as String);
}

/// Converts a Dart [DateTime] to an ISO 8601 string for SQLite storage.
String dateTimeToSql(DateTime value) => value.toIso8601String();

/// Converts a nullable [DateTime] to a nullable ISO 8601 string.
String? nullableDateTimeToSql(DateTime? value) => value?.toIso8601String();

// ── Date-only Conversion ────────────────────────────────────────────

/// Converts a SQLite TEXT date string (YYYY-MM-DD) to a Dart [DateTime].
DateTime? dateFromSql(dynamic value) {
  if (value == null) return null;
  return DateTime.parse(value as String);
}

/// Converts a Dart [DateTime] to a date-only string (YYYY-MM-DD).
String dateToSql(DateTime value) => value.toIso8601String().split('T').first;

// ── Boolean Conversion ──────────────────────────────────────────────

/// Converts a SQLite INTEGER (0/1) to a Dart [bool].
bool boolFromSql(dynamic value) {
  if (value == null) return false;
  if (value is bool) return value;
  if (value is int) return value != 0;
  return false;
}

/// Converts a Dart [bool] to an SQLite INTEGER (0/1).
int boolToSql(bool value) => value ? 1 : 0;

// ── JSON Conversion ─────────────────────────────────────────────────

/// Decodes a SQLite TEXT JSON string to a Dart [Map].
/// Returns null if the value is null or empty.
Map<String, dynamic>? jsonFromSql(dynamic value) {
  if (value == null) return null;
  if (value is String && value.isNotEmpty) {
    return jsonDecode(value) as Map<String, dynamic>;
  }
  return null;
}

/// Encodes a Dart [Map] to a JSON string for SQLite storage.
String? jsonToSql(Map<String, dynamic>? value) {
  if (value == null) return null;
  return jsonEncode(value);
}
