import 'package:cloud_firestore/cloud_firestore.dart';

// The Python prediction service may write numbers as int or double.

double? toDoubleOrNull(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

int? toIntOrNull(dynamic value) {
  if (value is num) return value.round();
  if (value is String) return int.tryParse(value);
  return null;
}

DateTime? toDateTimeOrNull(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  return null;
}
