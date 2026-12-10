import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:dexi_movil/core/api_client.dart';
import 'package:dexi_movil/core/session.dart';
import 'package:dexi_movil/screens/auth_screens.dart';

import 'app_test.dart' show json, MemoryStore;

/// Inicio de sesión bloqueado por intentos fallidos: el servidor responde 429
/// con los segundos que faltan y el botón queda desactivado con la cuenta regresiva.
void main() {
  Future<int> pumpLogin(WidgetTester tester, {String reason = 'account'}) async {
    var calls = 0;
    final api = ApiClient(
      baseUrl: 'https://dexi.test/api/v1',
      httpClient: MockClient((_) async {
        calls++;
        return json({
          'code': 'login_locked',
          'message': 'Por seguridad, esta cuenta quedó bloqueada por demasiados intentos fallidos. Intenta de nuevo en 3 s o pide al administrador que la desbloquee.',
          'retry_after': 3,
          'reason': reason,
        }, 429);
      }),
    );
    final session = Session(api, store: MemoryStore())..status = SessionStatus.signedOut;

    await tester.pumpWidget(
      ChangeNotifierProvider.value(value: session, child: const MaterialApp(home: LoginScreen())),
    );
    await tester.enterText(find.byType(TextFormField).at(0), 'ana@demo.test');
    await tester.enterText(find.byType(TextFormField).at(1), 'clave');
    await tester.tap(find.text('Ingresar'));
    await tester.pump();
    await tester.pump();
    return calls;
  }

  FilledButton button(WidgetTester tester) => tester.widget<FilledButton>(find.byType(FilledButton));

  testWidgets('bloqueado: botón desactivado con cuenta regresiva y vuelve solo', (tester) async {
    expect(await pumpLogin(tester), 1);

    expect(find.textContaining('esta cuenta quedó bloqueada'), findsOneWidget);
    expect(find.text('Podrás intentar en 0:03'), findsOneWidget);
    expect(button(tester).onPressed, isNull);

    // Enter en la contraseña tampoco manda nada mientras dura.
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Podrás intentar en 0:02'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Ingresar'), findsOneWidget);
    expect(button(tester).onPressed, isNotNull);
    expect(find.textContaining('esta cuenta quedó bloqueada'), findsNothing);
  });

  testWidgets('cuenta bloqueada: con otro correo se puede intentar; conexión bloqueada: no', (tester) async {
    await pumpLogin(tester);
    await tester.enterText(find.byType(TextFormField).at(0), 'otra@demo.test');
    await tester.pump();
    expect(button(tester).onPressed, isNotNull);
    await tester.pump(const Duration(seconds: 4));

    await pumpLogin(tester, reason: 'ip');
    await tester.enterText(find.byType(TextFormField).at(0), 'otra@demo.test');
    await tester.pump();
    expect(button(tester).onPressed, isNull);
    await tester.pump(const Duration(seconds: 4));
  });
}
