import 'dart:convert';
import 'dart:js_interop';

@JS('banglaPush')
external _Push? get _push;

extension type _Push(JSObject _) implements JSObject {
  external bool supported();
  external String permission();
  external JSPromise<JSString> subscribe(String key);
  external JSPromise<JSString> current();
  external JSPromise<JSString> unsubscribe();
  external void listen(JSFunction f);
}

bool pushSupported() {
  try {
    return _push?.supported() ?? false;
  } catch (_) {
    return false;
  }
}

String pushPermission() {
  try {
    return _push?.permission() ?? 'unsupported';
  } catch (_) {
    return 'unsupported';
  }
}

Future<Map<String, dynamic>?> pushSubscribe(String publicKey) async {
  final p = _push;
  if (p == null) return null;
  final s = (await p.subscribe(publicKey).toDart).toDart;
  return s.isEmpty ? null : (jsonDecode(s) as Map).cast<String, dynamic>();
}

Future<Map<String, dynamic>?> pushCurrent() async {
  final p = _push;
  if (p == null) return null;
  final s = (await p.current().toDart).toDart;
  return s.isEmpty ? null : (jsonDecode(s) as Map).cast<String, dynamic>();
}

Future<String> pushUnsubscribe() async {
  final p = _push;
  if (p == null) return '';
  return (await p.unsubscribe().toDart).toDart;
}

void pushListen(void Function(Map<String, dynamic>) f) {
  final p = _push;
  if (p == null) return;
  p.listen(
    ((JSString s) {
      try {
        f((jsonDecode(s.toDart) as Map).cast<String, dynamic>());
      } catch (_) {}
    }).toJS,
  );
}
