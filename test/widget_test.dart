import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recepies_proyect/main.dart';

Future<void> _pumpAuthPage(
  WidgetTester tester, {
  required Future<void> Function(String email, String password) onLogin,
  required Future<void> Function(String name, String email, String password)
  onRegister,
  Size viewport = const Size(800, 1200),
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      home: AuthPage(onLogin: onLogin, onRegister: onRegister),
    ),
  );
}

void main() {
  testWidgets('el formulario de login rechaza campos vacíos', (tester) async {
    await _pumpAuthPage(
      tester,
      onLogin: (email, password) async {},
      onRegister: (name, email, password) async {},
    );

    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Escribe un correo válido.'), findsOneWidget);
    expect(find.text('Usa al menos 6 caracteres.'), findsOneWidget);
  });

  testWidgets('el formulario cabe en una pantalla móvil estrecha', (
    tester,
  ) async {
    await _pumpAuthPage(
      tester,
      viewport: const Size(320, 640),
      onLogin: (email, password) async {},
      onRegister: (name, email, password) async {},
    );

    expect(find.byKey(const ValueKey('auth-submit')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el login muestra el error de credenciales de Firebase', (
    tester,
  ) async {
    await _pumpAuthPage(
      tester,
      onLogin: (email, password) async {
        throw FirebaseAuthException(code: 'wrong-password');
      },
      onRegister: (name, email, password) async {},
    );

    await tester.enterText(
      find.byKey(const ValueKey('auth-email')),
      'ana@example.com',
    );
    await tester.enterText(
      find.byKey(const ValueKey('auth-password')),
      'clave123',
    );
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Correo o contraseña incorrectos.'), findsOneWidget);
  });

  testWidgets('el login informa cuando no hay conexión con Firebase', (
    tester,
  ) async {
    await _pumpAuthPage(
      tester,
      onLogin: (email, password) async {
        throw FirebaseAuthException(code: 'network-request-failed');
      },
      onRegister: (name, email, password) async {},
    );

    await tester.enterText(
      find.byKey(const ValueKey('auth-email')),
      'ana@example.com',
    );
    await tester.enterText(
      find.byKey(const ValueKey('auth-password')),
      'clave123',
    );
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'No hay conexión con Firebase. Comprueba internet e intenta otra vez.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('el login envía credenciales válidas al servicio', (
    tester,
  ) async {
    String? submittedEmail;
    String? submittedPassword;
    await _pumpAuthPage(
      tester,
      onLogin: (email, password) async {
        submittedEmail = email;
        submittedPassword = password;
      },
      onRegister: (name, email, password) async {},
    );

    await tester.enterText(
      find.byKey(const ValueKey('auth-email')),
      'ana@example.com',
    );
    await tester.enterText(
      find.byKey(const ValueKey('auth-password')),
      'clave123',
    );
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();

    expect(submittedEmail, 'ana@example.com');
    expect(submittedPassword, 'clave123');
  });

  testWidgets('el registro valida nombre, correo y contraseña', (tester) async {
    await _pumpAuthPage(
      tester,
      onLogin: (email, password) async {},
      onRegister: (name, email, password) async {},
    );

    await tester.tap(find.text('¿No tienes cuenta? Regístrate'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Escribe tu nombre.'), findsOneWidget);
    expect(find.text('Escribe un correo válido.'), findsOneWidget);
    expect(find.text('Usa al menos 6 caracteres.'), findsOneWidget);
  });

  testWidgets('el registro envía los datos de la cuenta al servicio', (
    tester,
  ) async {
    String? submittedName;
    String? submittedEmail;
    String? submittedPassword;
    await _pumpAuthPage(
      tester,
      onLogin: (email, password) async {},
      onRegister: (name, email, password) async {
        submittedName = name;
        submittedEmail = email;
        submittedPassword = password;
      },
    );

    await tester.tap(find.text('¿No tienes cuenta? Regístrate'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('auth-name')), 'Ana');
    await tester.enterText(
      find.byKey(const ValueKey('auth-email')),
      'ana@example.com',
    );
    await tester.enterText(
      find.byKey(const ValueKey('auth-password')),
      'clave123',
    );
    await tester.tap(find.byKey(const ValueKey('auth-submit')));
    await tester.pumpAndSettle();

    expect(submittedName, 'Ana');
    expect(submittedEmail, 'ana@example.com');
    expect(submittedPassword, 'clave123');
  });
}
