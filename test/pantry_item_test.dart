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
}
