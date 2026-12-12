import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/dashboard_repository.dart';
import '../../services/api_service.dart';

enum DashboardConnection {
  signedOut('Não autenticado'),
  connected('API conectada'),
  expired('Sessão expirada. Entre novamente.'),
  unavailable('API indisponível');

  const DashboardConnection(this.label);

  final String label;
}

class DashboardViewModel extends ChangeNotifier {
  DashboardViewModel({
    DashboardRepository repository = const ApiDashboardRepository(),
  }) : _repository = repository;

  static const _empty = DashboardSnapshot(children: [], alerts: []);

  final DashboardRepository _repository;
  DashboardSnapshot _snapshot = _empty;
  DashboardConnection _connection = DashboardConnection.signedOut;
  Timer? _timer;
  String? _session;
  int _generation = 0;
  bool _refreshing = false;

  DashboardSnapshot get snapshot => _snapshot;
  DashboardConnection get connection => _connection;

  void start() {
    _timer ??= Timer.periodic(const Duration(seconds: 15), (_) {
      if (!_refreshing) unawaited(refresh());
    });
    unawaited(refresh());
  }

  Future<void> refresh() async {
    final generation = ++_generation;
    final session = _repository.session;
    if (session != _session) {
      _session = session;
      _snapshot = _empty;
      _connection = DashboardConnection.signedOut;
      notifyListeners();
    }
    if (session == null) {
      _refreshing = false;
      return;
    }

    _refreshing = true;
    bool isCurrent() =>
        generation == _generation && _repository.session == session;
    try {
      final result = await _repository.fetch();
      if (!isCurrent()) return;
      _snapshot = DashboardSnapshot(
        children: List.unmodifiable(result.children),
        alerts: List.unmodifiable(result.alerts),
      );
      _connection = DashboardConnection.connected;
      notifyListeners();
    } catch (error) {
      if (!isCurrent()) return;
      if (error is ApiRequestException && error.status == 401) {
        _snapshot = _empty;
        _connection = DashboardConnection.expired;
        try {
          await _repository.clearSession();
        } catch (error) {
          // A platform storage error should not expose an expired dashboard.
          debugPrint(
              'Could not clear the saved parent session: ${error.runtimeType}');
        }
        if (generation != _generation || _repository.session != null) return;
        _session = null;
      } else {
        _connection = DashboardConnection.unavailable;
      }
      notifyListeners();
    } finally {
      if (generation == _generation) _refreshing = false;
    }
  }

  @override
  void dispose() {
    _generation++;
    _timer?.cancel();
    super.dispose();
  }
}
