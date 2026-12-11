import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';

/// Closing the database while a query stream's listener is paused (M7.5).
///
/// Riverpod pauses providers nothing watches: while the app reopens after
/// a restore (or sits behind the app lock) every screen's streams are
/// paused. Drift's own close waited for each listener to take the stream's
/// end, which a paused listener never does, so the app stayed on "Opening
/// Centsy" on a phone.
void main() {
  test('a paused query listener does not hold the close', () async {
    final db = emptyDatabase();
    final sub = db.select(db.profileTable).watch().listen((_) {});
    await pumpEventQueue();
    sub.pause();

    await db.close().timeout(
      const Duration(seconds: 5),
      onTimeout: () => fail('close waited for the paused listener'),
    );

    // The connection is closed: nothing runs on it any more.
    await expectLater(db.customSelect('SELECT 1').get(), throwsA(anything));
    // The stream still ends once its listener goes.
    await sub.cancel();
  });

  test('closing twice is harmless', () async {
    final db = emptyDatabase();
    await db.close();
    await db.close();
  });
}
