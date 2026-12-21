import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

class ConnectionProvider extends ChangeNotifier {
  late final StreamSubscription<List<ConnectivityResult>> _changes;
  bool _hasInternet = true;
  bool get hasInternet => _hasInternet;

  ConnectionProvider() {
    _changes = Connectivity().onConnectivityChanged.listen(_update);
    checkHasInternet();
  }

  Future<void> checkHasInternet() async =>
      _update(await Connectivity().checkConnectivity());

  void _update(List<ConnectivityResult> results) {
    _hasInternet = !results.contains(ConnectivityResult.none);
    notifyListeners();
  }

  @override
  void dispose() {
    _changes.cancel();
    super.dispose();
  }
}
