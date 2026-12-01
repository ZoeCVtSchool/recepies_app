import 'package:flutter_test/flutter_test.dart';
import 'package:recepies_proyect/main.dart';

void main() {
  test(
    'a scanned pantry item retains its barcode after local serialization',
    () {
      final item = PantryItem(
        'Leche',
        '1 pieza',
        'Código 12345670',
        '📦',
        false,
        barcode: '12345670',
      );

      final restored = PantryItem.fromJson(item.toJson());

      expect(restored.name, item.name);
      expect(restored.barcode, item.barcode);
    },
  );

  test('a manually added pantry item retains its user-owned status after serialization', () {
    final item = PantryItem(
      'Manzana',
      '1 pieza',
      'Recién agregado',
      '🥕',
      false,
    );

    final restored = PantryItem.fromJson(item.toJson());

    expect(restored.name, item.name);
    expect(restored.barcode, isNull);
    expect(restored.isSample, isFalse);
  });

  test(
    'legacy pantry items default to user-owned rather than shared samples',
    () {
      final restored = PantryItem.fromJson({
        'name': 'Avena',
        'quantity': '1 bolsa',
        'expiry': 'Recién agregado',
        'emoji': '🥣',
        'isExpiring': false,
      });

      expect(restored.isSample, isFalse);
    },
  );
}
