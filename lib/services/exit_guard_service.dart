import 'exit_guard_service_stub.dart'
    if (dart.library.js_interop) 'exit_guard_service_web.dart' as impl;

class ExitGuardService {
  static void registerBackHandler(void Function() onBack) {
    impl.registerBackHandler(onBack);
  }

  static void ensureGuard() {
    impl.ensureGuard();
  }

  static Future<void> exitApp() {
    return impl.exitApp();
  }
}
