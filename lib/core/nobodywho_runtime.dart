import 'package:nobodywho/nobodywho.dart' as nobodywho;

abstract final class NobodyWhoRuntime {
  static Future<void>? _initialization;

  static Future<void> ensureInitialized() =>
      _initialization ??= nobodywho.NobodyWho.init();
}
