import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/app.dart';
import 'package:hatirla/researcher/pin.dart';
import 'package:material_ui/material_ui.dart';

const h100k =
    r'pbkdf2_sha256$100000$AAECAwQFBgcICQoLDA0ODw==$hp5sg1DFvrCsw5n7qsO2DSIEM4lrJqZHc00NjxWG4fo=';
const h1k =
    r'pbkdf2_sha256$1000$AAECAwQFBgcICQoLDA0ODw==$7fZMZOgrMijVeb0ydS7z7gIyRgWGPAnD0qgDV4cltsQ=';

void main() {
  test('server hash verifies', () {
    expect(verifyPinSync('1234', h100k), isTrue);
    expect(verifyPinSync('0042', h1k), isTrue);
  });

  test('wrong pin fails', () => expect(verifyPinSync('1235', h100k), isFalse));

  test('other algorithm or broken string fails', () {
    expect(
      verifyPinSync('1234', h100k.replaceFirst('pbkdf2_sha256', 'md5')),
      isFalse,
    );
    expect(verifyPinSync('1234', 'bozuk'), isFalse);
    expect(verifyPinSync('1234', r'pbkdf2_sha256$x$AAEC$AAEC'), isFalse);
    expect(verifyPinSync('1234', r'pbkdf2_sha256$1000$***$AAEC'), isFalse);
    expect(
      verifyPinSync('1234', r'pbkdf2_sha256$0$AAECAwQFBgcICQoLDA0ODw==$AAEC'),
      isFalse,
    );
  });

  test('verifyPin runs in an isolate', () async {
    expect(await verifyPin('0042', h1k), isTrue);
  });

  testWidgets('pin dialog rejects a wrong pin and accepts the right one', (
    t,
  ) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    bool? result;
    await t.pumpWidget(
      HatirlaApp(
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () async => result = await showPinDialog(
              c,
              (p) async => verifyPinSync(p, h1k),
            ),
            child: const Text('aç'),
          ),
        ),
      ),
    );
    await t.tap(find.text('aç'));
    await t.pumpAndSettle();
    for (final d in '1111'.split('')) {
      await t.tap(find.byKey(Key('pin-$d')));
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(find.text('PIN yanlış'), findsOneWidget);
    for (final d in '0042'.split('')) {
      await t.tap(find.byKey(Key('pin-$d')));
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(result, isTrue);
  });

  testWidgets('pin keys are at least 72 dp', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      HatirlaApp(
        home: Builder(
          builder: (c) {
            return TextButton(
              onPressed: () => showPinDialog(c, (_) async => false),
              child: const Text('aç'),
            );
          },
        ),
      ),
    );
    await t.tap(find.text('aç'));
    await t.pumpAndSettle();
    expect(
      t.getSize(find.byKey(const Key('pin-5'))).height,
      greaterThanOrEqualTo(72),
    );
  });
}
