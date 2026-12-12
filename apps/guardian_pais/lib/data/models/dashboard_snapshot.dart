class ApiChild {
  const ApiChild({
    required this.id,
    required this.parentId,
    required this.name,
    required this.ageGroup,
    required this.status,
    required this.createdAt,
    this.protectionSources = const [],
    this.protectionRevision = 0,
    this.reportedRevision,
    this.reportedStatus,
    this.reportedAt,
  });
  final String id, parentId, name, ageGroup, status, createdAt;
  final List<String> protectionSources;
  final int protectionRevision;
  final int? reportedRevision;
  final String? reportedStatus;
  final DateTime? reportedAt;

  String protectionLabel(DateTime now) {
    if (status != 'linked') return 'Aguardando pareamento';
    final lastReport = reportedAt;
    if (lastReport == null ||
        now.difference(lastReport) >= const Duration(seconds: 45)) {
      return 'Sem comunicação';
    }
    if (reportedRevision != protectionRevision) return 'Aguardando atualização';
    return switch (reportedStatus) {
      'active' => 'Ativo',
      'paused' => 'Pausado',
      _ => 'Sem comunicação',
    };
  }

  factory ApiChild.fromJson(Map<String, dynamic> json) {
    final report = json['protectionReport'] as Map<String, dynamic>?;
    return ApiChild(
      id: '${json['id']}',
      parentId: '${json['parentId']}',
      name: '${json['name']}',
      ageGroup: '${json['ageGroup']}',
      status: '${json['status']}',
      createdAt: '${json['createdAt']}',
      protectionSources:
          (json['protectionSources'] as List?)?.whereType<String>().toList() ??
              const [],
      protectionRevision: json['protectionRevision'] as int? ?? 0,
      reportedRevision: report?['revision'] as int?,
      reportedStatus: report?['status'] as String?,
      reportedAt: DateTime.tryParse(report?['reportedAt'] as String? ?? ''),
    );
  }
}

class ApiAlert {
  const ApiAlert(
      {required this.id,
      required this.childId,
      required this.category,
      required this.severity,
      required this.source,
      required this.occurredAt,
      required this.confirmationState,
      this.contested = false});
  final String id,
      childId,
      category,
      severity,
      source,
      occurredAt,
      confirmationState;
  final bool contested;
  String get originLabel => switch (source) {
        'guardian-kids-notification' =>
          'API · Notificação analisada pelo Guardian Kids',
        'guardian-kids-local' => 'API · Teste manual do Guardian Kids',
        _ => 'API · Origem não reconhecida',
      };
  String get summary => switch (category) {
        'secret-sharing' => 'Possível pedido de segredo',
        'platform-change' => 'Possível convite para outro aplicativo',
        'personal-data' => 'Possível solicitação de dados pessoais',
        _ => 'Possível sinal de risco',
      };
  factory ApiAlert.fromJson(Map<String, dynamic> j) => ApiAlert(
      id: '${j['id']}',
      childId: '${j['childId']}',
      category: '${j['category']}',
      severity: '${j['severity']}',
      source: '${j['source']}',
      occurredAt: '${j['occurredAt']}',
      confirmationState: '${j['confirmationState']}',
      contested: j['contested'] == true);
}

class DashboardSnapshot {
  const DashboardSnapshot({required this.children, required this.alerts});
  final List<ApiChild> children;
  final List<ApiAlert> alerts;
}
