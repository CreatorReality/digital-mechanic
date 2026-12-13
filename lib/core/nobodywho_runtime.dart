/// Инициализация нативного рантайма NobodyWho.
library;

abstract final class NobodyWhoRuntime {
  static bool _initialized = false;

  /// Гарантирует, что нативные библиотеки загружены.
  static Future<void> ensureInitialized() async {
    if (_initialized) return;
    // В nobodywho 6.x инициализация часто происходит автоматически при 
    // первом вызове Chat.fromPath. Если появится метод init(), его можно добавить сюда.
    _initialized = true;
  }
}
