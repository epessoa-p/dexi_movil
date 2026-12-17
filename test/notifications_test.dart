import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:dexi_movil/core/api_client.dart';
import 'package:dexi_movil/core/models.dart';
import 'package:dexi_movil/core/session.dart';
import 'package:dexi_movil/screens/notification_screens.dart';

import 'app_test.dart' show json, MemoryStore, profileJson;

/// Campana: el globo muestra lo pendiente y lo nuevo; la pantalla lista ambas
/// cosas y avisa al servidor que las novedades ya se vieron.
void main() {
  setUpAll(() => initializeDateFormatting('es'));

  testWidgets('globo con el número, lista de pendientes y novedades, y se marcan como vistas', (tester) async {
    final calls = <String>[];
    var seen = false;
    final api = ApiClient(
      baseUrl: 'https://dexi.test/api/v1',
      httpClient: MockClient((request) async {
        calls.add('${request.method} ${request.url.path}');
        if (request.url.path.endsWith('/notifications/seen')) {
          seen = true;
          return json({'ok': true});
        }
        return json({
          'badge': seen ? 1 : 2,
          'unread': seen ? 0 : 1,
          'alerts': [
            {'key': 'low', 'icon': 'bi-graph-down-arrow', 'tone': 'warning', 'title': 'Productos bajo el stock mínimo', 'hint': 'Conviene reponerlos', 'count': 3, 'section': 'inventory'},
          ],
          'updates': [
            {'id': 1, 'title': 'Nueva campana de notificaciones', 'body': 'Te avisa lo pendiente.', 'icon': 'bi-bell', 'published_at': '2026-12-15T13:00:00+00:00', 'unread': !seen},
          ],
        });
      }),
    );
    final session = Session(api, store: MemoryStore())
      ..profile = Profile.fromJson(profileJson(company: {'id': 1, 'name': 'Clínica Demo'}))
      ..status = SessionStatus.ready;

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: session,
        child: MaterialApp(home: Scaffold(appBar: AppBar(actions: const [NotificationBell()]))),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2'), findsOneWidget);

    await tester.tap(find.byType(NotificationBell));
    await tester.pumpAndSettle();
    expect(find.text('Productos bajo el stock mínimo'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('Nueva campana de notificaciones'), findsOneWidget);
    expect(find.text('Nueva'), findsOneWidget);
    expect(calls, contains('POST /api/v1/notifications/seen'));

    // Al volver, el globo baja: la novedad ya se vio, el pendiente sigue.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
  });
}
