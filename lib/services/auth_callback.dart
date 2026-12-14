import 'package:flutter/foundation.dart';

/// El SDK valida el enlace. Este estado no concede acceso ni asigna roles.
class AuthCallback extends ChangeNotifier {
  bool awaitingExchange = false;
  bool passwordSetup = false;
  bool accepts(Uri uri) {
    if (uri.scheme != 'ecoquest' ||
        uri.host != 'auth-callback' ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.hasPort ||
        uri.userInfo.isNotEmpty) {
      return false;
    }
    try {
      final values = {
        ...uri.queryParameters,
        ...Uri.splitQueryString(uri.fragment),
      };
      if (![
        'code',
        'access_token',
        'error',
        'error_code',
        'error_description',
      ].any(values.containsKey)) {
        return false;
      }
      awaitingExchange = true;
      passwordSetup = ['invite', 'recovery'].contains(values['type']);
      notifyListeners();
      return true;
    } on FormatException {
      return false;
    }
  }

  void consumed() {
    awaitingExchange = false;
    passwordSetup = false;
  }
}
