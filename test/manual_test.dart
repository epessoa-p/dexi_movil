import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:dexi_movil/screens/manual_screen.dart';

import 'app_test.dart' show json;
import 'screens_test.dart' show app, sessionWith;

Map<String, dynamic> manual({bool partial = true}) => {
  'partial': partial,
  'sections': [
    {
      'key': 'clinica',
      'label': 'Atención clínica',
      'color': '#059669',
      'topics': [
        {
          'key': 'm-consultations-index',
          'title': 'Consultas y odontograma',
          'menu': 'Consultas',
          'summary': 'Donde trabaja el odontólogo.',
          'steps': ['Abre la consulta con «Atender».', 'Cierra y firma.'],
          'tips': ['Una consulta cerrada ya no se cambia.'],
        },
      ],
    },
    {
      'key': 'ventas',
      'label': 'Ventas y caja',
      'color': '#EA580C',
      'topics': [
        {
          'key': 'm-sales-index',
          'title': 'Ventas',
          'menu': 'Ventas',
          'summary': 'Todas las ventas y el crédito pendiente.',
          'steps': ['Usa los filtros.'],
          'tips': [],
        },
      ],
    },
  ],
};

void main() {
  setUpAll(() => initializeDateFormatting('es'));

  testWidgets('manual: muestra los temas que manda el servidor, busca sin tildes y abre los pasos', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);
    final client = MockClient((request) async => json(manual()));
    final session = sessionWith(client, permissions: ['consultations.view', 'sales.view'], features: ['historia_clinica', 'ventas']);

    await tester.pumpWidget(app(session, const ManualScreen()));
    await tester.pumpAndSettle();

    expect(find.textContaining('solo lo que tu cargo puede usar'), findsOneWidget);
    expect(find.text('ATENCIÓN CLÍNICA'), findsOneWidget);
    expect(find.text('Consultas y odontograma'), findsOneWidget);
    expect(find.text('Ventas'), findsOneWidget);

    // Abrir un tema muestra sus pasos y consejos.
    await tester.tap(find.text('Consultas y odontograma'));
    await tester.pumpAndSettle();
    expect(find.text('Abre la consulta con «Atender».'), findsOneWidget);
    expect(find.text('Una consulta cerrada ya no se cambia.'), findsOneWidget);

    // «credito» encuentra «crédito»; los demás temas se esconden.
    await tester.enterText(find.byType(TextField), 'credito');
    await tester.pumpAndSettle();
    expect(find.text('Ventas'), findsOneWidget);
    expect(find.text('Consultas y odontograma'), findsNothing);
    expect(find.text('Usa los filtros.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.textContaining('No hay temas con «zzz»'), findsOneWidget);
  });

  testWidgets('manual: quien ve todo no recibe el aviso', (tester) async {
    final client = MockClient((request) async => json(manual(partial: false)));
    await tester.pumpWidget(app(sessionWith(client), const ManualScreen()));
    await tester.pumpAndSettle();
    expect(find.textContaining('solo lo que tu cargo puede usar'), findsNothing);
  });
}
