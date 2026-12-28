import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:rebel_sales/core/ui/person_avatar.dart';
import 'package:rebel_sales/features/admin/data/admin_gateway.dart';
import 'package:rebel_sales/features/profile/data/photo_picker.dart';
import 'package:rebel_sales/features/profile/data/profile_gateway.dart';

import '../../support/admin_fixtures.dart';
import '../../support/fake_admin_gateway.dart';
import '../../support/fake_auth.dart';
import '../../support/fake_profile_gateway.dart';
import '../../support/test_app.dart';

Uint8List _png() {
  final photo = img.Image(width: 300, height: 200);
  img.fill(photo, color: img.ColorRgb8(10, 120, 200));
  return img.encodePng(photo);
}

void main() {
  late FakeProfileGateway server;
  Uint8List? picked;

  setUp(() {
    server = FakeProfileGateway()..me = admin.id;
    picked = _png();
  });

  Future<void> openProfile(WidgetTester tester) async {
    await pumpApp(
      tester,
      signedInAs: admin,
      overrides: [
        adminGatewayProvider.overrideWithValue(
          FakeAdminGateway()..seedSample(),
        ),
        profileGatewayProvider.overrideWithValue(server),
        photoPickerProvider.overrideWithValue(
          ({required bool camera}) async => picked,
        ),
      ],
    );
    await tapAndSettle(tester, find.text('Mais'));
    await tapAndSettle(tester, find.text('Meu perfil'));
  }

  Uint8List? shownPhoto(WidgetTester tester) =>
      tester.widget<PersonAvatar>(find.byType(PersonAvatar).first).photo;

  testWidgets('sem foto mostra iniciais e avisa que precisa de internet', (
    tester,
  ) async {
    await openProfile(tester);
    expect(find.textContaining('Precisa de internet'), findsOneWidget);
    expect(shownPhoto(tester), isNull);
    // Os testes rodam como Android: há câmera.
    expect(find.text('Tirar foto'), findsOneWidget);
  });

  testWidgets('escolhe foto: reduz, envia e mostra', (tester) async {
    await openProfile(tester);
    await tester.runAsync(() async {
      await tester.tap(find.text('Escolher foto'));
      // A redução roda em outro isolate.
      for (var i = 0; i < 50 && server.files.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();

    expect(server.files, hasLength(1));
    final sent = img.decodeJpg(server.files.values.single)!;
    expect(sent.width, 256);
    expect(find.text('Foto trocada.'), findsOneWidget);
    expect(shownPhoto(tester), isNotNull);
  });

  testWidgets('sem internet: mostra o erro e continua com as iniciais', (
    tester,
  ) async {
    await openProfile(tester);
    server.failNext = Exception('offline');
    await tester.runAsync(() async {
      await tester.tap(find.text('Escolher foto'));
      for (var i = 0; i < 50; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        if (server.failNext == null) break;
      }
    });
    await tester.pumpAndSettle();
    expect(find.textContaining('Sem conexão com o servidor'), findsOneWidget);
    expect(server.files, isEmpty);
    expect(shownPhoto(tester), isNull);
  });

  testWidgets('desistir de escolher não envia nada', (tester) async {
    picked = null;
    await openProfile(tester);
    await tapAndSettle(tester, find.text('Escolher foto'));
    expect(server.files, isEmpty);
    expect(find.textContaining('Sem conexão'), findsNothing);
  });
}
