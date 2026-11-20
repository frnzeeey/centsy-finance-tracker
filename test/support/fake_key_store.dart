import 'package:centsy_finance_tracker/core/database/database_key_store.dart';

/// In-memory key store for tests. [persist] = false simulates a keystore
/// that silently drops writes.
class FakeKeyStore implements DatabaseKeyStore {
  FakeKeyStore({this.key, this.persist = true});
  String? key;
  final bool persist;
  int writes = 0;

  @override
  Future<String?> readKey() async => key;

  @override
  Future<void> writeKey(String hexKey) async {
    writes++;
    if (persist) key = hexKey;
  }
}
