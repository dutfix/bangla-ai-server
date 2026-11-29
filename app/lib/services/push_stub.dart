bool pushSupported() => false;
String pushPermission() => 'unsupported';
Future<Map<String, dynamic>?> pushSubscribe(String publicKey) async => null;
Future<Map<String, dynamic>?> pushCurrent() async => null;
Future<String> pushUnsubscribe() async => '';
void pushListen(void Function(Map<String, dynamic>) f) {}
