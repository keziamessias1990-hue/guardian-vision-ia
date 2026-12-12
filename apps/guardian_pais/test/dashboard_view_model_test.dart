import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:guardian_pais/data/dashboard_repository.dart';
import 'package:guardian_pais/data/models/dashboard_snapshot.dart';
import 'package:guardian_pais/ui/dashboard/dashboard_view_model.dart';

class _Repository implements DashboardRepository {
  @override
  String? session = 'first';

  final requests = <Completer<DashboardSnapshot>>[];

  @override
  Future<void> clearSession() async => session = null;

  @override
  Future<DashboardSnapshot> fetch() {
    final request = Completer<DashboardSnapshot>();
    requests.add(request);
    return request.future;
  }
}

DashboardSnapshot _data(String id) => DashboardSnapshot(
      children: [
        ApiChild(
            id: id,
            parentId: '',
            name: id,
            ageGroup: '',
            status: '',
            createdAt: ''),
      ],
      alerts: const [],
    );

void main() {
  test(
      'keeps the latest dashboard when concurrent requests finish out of order',
      () async {
    final repository = _Repository();
    final dashboard = DashboardViewModel(repository: repository);
    addTearDown(dashboard.dispose);

    final older = dashboard.refresh();
    final newer = dashboard.refresh();
    repository.requests[1].complete(_data('newer'));
    await newer;
    repository.requests[0].complete(_data('older'));
    await older;

    expect(dashboard.snapshot.children.single.id, 'newer');
  });

  test('clears the previous family immediately when the account changes',
      () async {
    final repository = _Repository();
    final dashboard = DashboardViewModel(repository: repository);
    addTearDown(dashboard.dispose);

    final first = dashboard.refresh();
    repository.requests[0].complete(_data('first'));
    await first;
    final delayed = dashboard.refresh();

    repository.session = 'second';
    final second = dashboard.refresh();
    expect(dashboard.snapshot.children, isEmpty);

    repository.requests[1].complete(_data('first'));
    await delayed;
    expect(dashboard.snapshot.children, isEmpty);

    repository.requests[2].complete(_data('second'));
    await second;
    expect(dashboard.snapshot.children.single.id, 'second');
  });
}
