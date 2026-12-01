import 'dart:convert';
import 'dart:math' as math;

String? validateRequiredText(String? value) =>
    value == null || value.trim().isEmpty ? 'Este campo es obligatorio.' : null;

String? validateEmailAddress(String? value) {
  final email = value?.trim() ?? '';
  final valid = RegExp(
    r"^[A-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Z0-9](?:[A-Z0-9-]{0,61}[A-Z0-9])?(?:\.[A-Z0-9](?:[A-Z0-9-]{0,61}[A-Z0-9])?)+$",
    caseSensitive: false,
  ).hasMatch(email);
  return valid ? null : 'Escribe un correo válido.';
}

String? validatePassword(String? value) =>
    (value ?? '').length < 6 ? 'Usa al menos 6 caracteres.' : null;

bool canSubmitMessage(String message, {required bool hasAttachment}) =>
    message.trim().isNotEmpty || hasAttachment;

String? normalizeFoodBarcode(String? value) {
  final barcode = value?.trim();
  if (barcode == null || !RegExp(r'^(?:\d{8}|\d{12,14})$').hasMatch(barcode)) {
    return null;
  }
  return barcode;
}

String localMessagesStorageKey(String uid) => 'smartpantry_messages_$uid';

String pantryStorageKey(String uid) => 'smartpantry_pantry_$uid';

String scannedPantryStorageKey(String uid) => 'smartpantry_scanned_pantry_$uid';

String incidentDocumentId(String uid, String code) =>
    '${uid}_${base64Url.encode(utf8.encode(code.toUpperCase())).replaceAll('=', '')}';

String? validateIncidentSave({
  required Iterable<({String code, String? documentId})> existing,
  required String code,
  String? documentId,
}) {
  final incidents = existing.toList(growable: false);
  if (documentId != null &&
      !incidents.any((incident) => incident.documentId == documentId)) {
    return 'El reporte ya no está en la lista de este usuario.';
  }

  final duplicate = incidents.any(
    (incident) =>
        incident.code.toLowerCase() == code.toLowerCase() &&
        incident.documentId != documentId,
  );
  return duplicate ? 'El identificador ya existe.' : null;
}

class DurationMetrics {
  const DurationMetrics({
    required this.count,
    required this.minimum,
    required this.maximum,
    required this.average,
    required this.standardDeviation,
  });

  final int count;
  final Duration minimum;
  final Duration maximum;
  final Duration average;
  final Duration standardDeviation;
}

DurationMetrics summarizeDurations(Iterable<Duration> durations) {
  final values = durations.map((duration) => duration.inMicroseconds).toList();
  if (values.isEmpty) {
    throw ArgumentError.value(durations, 'durations', 'Must not be empty.');
  }

  final total = values.fold<int>(0, (sum, value) => sum + value);
  final average = total / values.length;
  final variance =
      values.fold<double>(
        0,
        (sum, value) => sum + math.pow(value - average, 2).toDouble(),
      ) /
      values.length;

  return DurationMetrics(
    count: values.length,
    minimum: Duration(microseconds: values.reduce(math.min)),
    maximum: Duration(microseconds: values.reduce(math.max)),
    average: Duration(microseconds: average.round()),
    standardDeviation: Duration(microseconds: math.sqrt(variance).round()),
  );
}

double calculateTransferRateMbps({
  required int bytes,
  required Duration elapsed,
}) {
  if (bytes < 0) {
    throw ArgumentError.value(bytes, 'bytes', 'Must not be negative.');
  }
  if (elapsed <= Duration.zero) {
    throw ArgumentError.value(elapsed, 'elapsed', 'Must be positive.');
  }
  return bytes * 8 / elapsed.inMicroseconds;
}
