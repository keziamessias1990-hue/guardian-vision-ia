import '../services/api_service.dart';

abstract interface class DashboardRepository {
  String? get session;
  Future<void> clearSession();
  Future<DashboardSnapshot> fetch();
}

class ApiDashboardRepository implements DashboardRepository {
  const ApiDashboardRepository();

  @override
  String? get session => ApiService.accessToken;

  @override
  Future<void> clearSession() => ApiService.clearSession();

  @override
  Future<DashboardSnapshot> fetch() => ApiService.fetchDashboard();
}
