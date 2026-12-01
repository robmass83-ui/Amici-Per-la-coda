import 'dart:async';

import 'package:amici_per_la_coda/features/boxes/box_logic.dart';
import 'package:amici_per_la_coda/features/boxes/boxes_page.dart';
import 'package:amici_per_la_coda/features/boxes/edit_box_sheet.dart';
import 'package:amici_per_la_coda/features/boxes/rename_settore_sheet.dart';
import 'package:amici_per_la_coda/router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/dog_fixtures.dart';
import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_box_repository.dart';
import '../../helpers/fake_dog_repository.dart';
import '../../helpers/pump_app.dart';

void main() {
  final boxes = [
    testBox(id: 'a_1', settore: 'A', numero: '1'),
    testBox(id: 'b_1', settore: 'B', numero: '1'),
    testBox(id: 'b_2', settore: 'B', numero: '2'),
  ];

  test('boxDuplicato confronta settore e numero senza maiuscole né spazi', () {
    expect(
      boxDuplicato(boxes, settore: ' a ', numero: '1'),
      'Esiste già il box a 1',
    );
    expect(boxDuplicato(boxes, settore: 'A', numero: '2'), isNull);
    expect(
      boxDuplicato(boxes, settore: 'A', numero: '1', escludiId: 'a_1'),
      isNull,
    );
  });

  Future<InMemoryBoxRepository> pump(WidgetTester tester) async {
    final repo = InMemoryBoxRepository(boxes);
    final auth = FakeAuthRepository();
    await auth.signIn(
      email: 'giovanna@amiciperlacoda.it',
      password: 'corretta',
    );
    await pumpApp(
      tester,
      auth: auth,
      size: const Size(360, 900),
      initialLocation: AppRoutes.box,
      dogs: InMemoryDogRepository(const []),
      boxes: repo,
      dogListNow: DateTime(2026, 9, 8),
    );
    return repo;
  }

  testWidgets('box duplicato rifiutato in creazione', (tester) async {
    final repo = await pump(tester);
    await tester.tap(find.byKey(BoxesPage.addKey));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(EditBoxSheet.settoreKey), ' a ');
    await tester.enterText(find.byKey(EditBoxSheet.numeroKey), '1');
    await tester.enterText(find.byKey(EditBoxSheet.capienzaKey), '3');
    await tester.tap(find.byKey(EditBoxSheet.saveKey));
    await tester.pumpAndSettle();

    expect(find.text('Esiste già il box a 1'), findsOneWidget);
    final saved = await repo.watchAll().first;
    expect(saved, hasLength(3));
    expect(saved.firstWhere((b) => b.id == 'a_1').capienza, 4);
  });

  testWidgets('box nuovo ottiene un id univoco', (tester) async {
    final repo = await pump(tester);
    await tester.tap(find.byKey(BoxesPage.addKey));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(EditBoxSheet.settoreKey), 'C');
    await tester.enterText(find.byKey(EditBoxSheet.numeroKey), '1');
    await tester.enterText(find.byKey(EditBoxSheet.capienzaKey), '3');
    await tester.tap(find.byKey(EditBoxSheet.saveKey));
    await tester.pumpAndSettle();

    final saved = await repo.watchAll().first;
    expect(saved, hasLength(4));
    expect(saved.last.id, startsWith('box_'));
  });

  testWidgets('rinomina settore che crea duplicato rifiutata', (tester) async {
    final repo = await pump(tester);
    unawaited(
      RenameSettoreSheet.open(tester.element(find.byType(BoxesPage)), da: 'B'),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(RenameSettoreSheet.nomeKey), 'A');
    await tester.tap(find.byKey(RenameSettoreSheet.saveKey));
    await tester.pumpAndSettle();

    expect(find.text('Esiste già il box A 1'), findsOneWidget);
    final saved = await repo.watchAll().first;
    expect(saved.where((b) => b.settore == 'B'), hasLength(2));
  });
}
