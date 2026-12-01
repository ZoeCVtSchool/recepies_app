import 'package:flutter_test/flutter_test.dart';
import 'package:recepies_proyect/src/white_box_logic.dart';

void main() {
  group('validateRequiredText — validation paths', () {
    test('rejects null, empty, and whitespace-only input', () {
      expect(validateRequiredText(null), 'Este campo es obligatorio.');
      expect(validateRequiredText(''), 'Este campo es obligatorio.');
      expect(validateRequiredText('   '), 'Este campo es obligatorio.');
    });

    test('accepts text containing non-whitespace characters', () {
      expect(validateRequiredText('  Router  '), isNull);
    });
  });

  group('validateEmailAddress — format decisions and boundaries', () {
    test('rejects missing and malformed addresses', () {
      for (final value in [
        null,
        '',
        'abc',
        'a@',
        'a@.com',
        'a b@example.com',
      ]) {
        expect(validateEmailAddress(value), 'Escribe un correo válido.');
      }
    });

    test('accepts a normal address and trims surrounding whitespace', () {
      expect(validateEmailAddress(' user@example.com '), isNull);
    });

    test('accepts uppercase addresses', () {
      expect(validateEmailAddress('USER@EXAMPLE.COM'), isNull);
    });
  });

  group('validatePassword — minimum-length boundary', () {
    test('rejects five characters and accepts six', () {
      expect(validatePassword('12345'), 'Usa al menos 6 caracteres.');
      expect(validatePassword('123456'), isNull);
    });

    test('rejects null and empty input', () {
      expect(validatePassword(null), 'Usa al menos 6 caracteres.');
      expect(validatePassword(''), 'Usa al menos 6 caracteres.');
    });
  });

  group('canSubmitMessage — compound condition paths', () {
    test('rejects blank text without an attachment', () {
      expect(canSubmitMessage('', hasAttachment: false), isFalse);
      expect(canSubmitMessage('  \n ', hasAttachment: false), isFalse);
    });

    group('normalizeFoodBarcode — supported product codes', () {
      test('accepts GTIN-sized numeric codes and trims whitespace', () {
        for (final code in [
          '12345670',
          '123456789012',
          '1234567890123',
          '12345678901234',
        ]) {
          expect(normalizeFoodBarcode(' $code '), code);
        }
      });

      test('local account data uses separate storage keys per UID', () {
        expect(
          localMessagesStorageKey('account-a'),
          isNot(localMessagesStorageKey('account-b')),
        );
        expect(
          pantryStorageKey('account-a'),
          isNot(pantryStorageKey('account-b')),
        );
        expect(
          scannedPantryStorageKey('account-a'),
          isNot(scannedPantryStorageKey('account-b')),
        );
      });

      test('rejects empty, non-numeric, and unsupported lengths', () {
        for (final code in [null, '', 'abc12345', '1234567', '12345678901']) {
          expect(normalizeFoodBarcode(code), isNull);
        }
      });
    });

    test('accepts nonblank text or an attachment', () {
      expect(canSubmitMessage('help', hasAttachment: false), isTrue);
      expect(canSubmitMessage('', hasAttachment: true), isTrue);
    });
  });

  group('incidentDocumentId — deterministic key generation', () {
    test('uses the owner and normalized code', () {
      expect(incidentDocumentId('user-1', 'rep001'), 'user-1_UkVQMDAx');
      expect(
        incidentDocumentId('user-1', 'REP001'),
        incidentDocumentId('user-1', 'rep001'),
      );
    });

    test('encodes characters that are not safe in a document path', () {
      final result = incidentDocumentId('user-1', 'REP/001');
      expect(result.startsWith('user-1_'), isTrue);
      expect(result.contains('/'), isFalse);
    });
  });

  group('validateIncidentSave — write preconditions', () {
    const records = [
      (code: 'REP001', documentId: 'owner_REP001'),
      (code: 'REP002', documentId: 'owner_REP002'),
    ];

    test('allows a new unique record', () {
      expect(validateIncidentSave(existing: records, code: 'REP003'), isNull);
    });

    test('rejects an identifier duplicate ignoring case', () {
      expect(
        validateIncidentSave(existing: records, code: 'rep001'),
        'El identificador ya existe.',
      );
    });

    test('allows editing a record without treating itself as duplicate', () {
      expect(
        validateIncidentSave(
          existing: records,
          code: 'REP001',
          documentId: 'owner_REP001',
        ),
        isNull,
      );
    });

    test('rejects editing a record absent from the loaded owner list', () {
      expect(
        validateIncidentSave(
          existing: records,
          code: 'REP999',
          documentId: 'foreign_REP999',
        ),
        'El reporte ya no está en la lista de este usuario.',
      );
    });
  });

  group('performance metrics — boundaries and exceptional inputs', () {
    test('calculates count, minimum, maximum, average, and variation', () {
      final result = summarizeDurations([
        const Duration(milliseconds: 10),
        const Duration(milliseconds: 20),
        const Duration(milliseconds: 30),
      ]);

      expect(result.count, 3);
      expect(result.minimum, const Duration(milliseconds: 10));
      expect(result.maximum, const Duration(milliseconds: 30));
      expect(result.average, const Duration(milliseconds: 20));
      expect(result.standardDeviation.inMilliseconds, closeTo(8, 1));
    });

    test('rejects an empty sample', () {
      expect(() => summarizeDurations([]), throwsArgumentError);
    });

    test('calculates throughput in megabits per second', () {
      expect(
        calculateTransferRateMbps(
          bytes: 1000000,
          elapsed: const Duration(seconds: 1),
        ),
        8,
      );
    });

    test('rejects negative bytes and zero-duration transfers', () {
      expect(
        () => calculateTransferRateMbps(
          bytes: -1,
          elapsed: const Duration(seconds: 1),
        ),
        throwsArgumentError,
      );
      expect(
        () => calculateTransferRateMbps(bytes: 10, elapsed: Duration.zero),
        throwsArgumentError,
      );
    });
  });
}
