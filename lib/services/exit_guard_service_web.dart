import 'dart:js_interop';

@JS('gsiRegisterBackHandler')
external void _jsRegisterBackHandler(JSFunction callback);

@JS('gsiEnsureBackGuard')
external void _jsEnsureBackGuard();

@JS('gsiExitApp')
external void _jsExitApp();

void registerBackHandler(void Function() onBack) {
  _jsRegisterBackHandler(onBack.toJS);
}

void ensureGuard() {
  _jsEnsureBackGuard();
}

Future<void> exitApp() async {
  _jsExitApp();
}
