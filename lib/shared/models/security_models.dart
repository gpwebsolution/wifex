enum SecuritySeverity {
  critical('Crítica', 'critical'),
  high('Alta', 'high'),
  medium('Média', 'medium'),
  low('Baixa', 'low'),
  info('Informativa', 'info');

  const SecuritySeverity(this.label, this.key);

  final String label;
  final String key;

  static SecuritySeverity fromKey(String key) {
    return SecuritySeverity.values.firstWhere(
      (e) => e.key == key,
      orElse: () => SecuritySeverity.info,
    );
  }
}

class SecurityIssue {
  const SecurityIssue({
    required this.id,
    required this.title,
    required this.description,
    required this.severity,
    required this.evidence,
    required this.consequences,
    required this.recommendation,
    required this.penalty,
  });

  final String id;
  final String title;
  final String description;
  final SecuritySeverity severity;
  final String evidence;
  final String consequences;
  final String recommendation;
  final int penalty;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'severity': severity.key,
    'evidence': evidence,
    'consequences': consequences,
    'recommendation': recommendation,
    'penalty': penalty,
  };
}

class SecurityGrade {
  const SecurityGrade(this.label, this.key);

  final String label;
  final String key;

  static SecurityGrade fromScore(int score) {
    if (score >= 90) return const SecurityGrade('Excelente', 'excellent');
    if (score >= 70) return const SecurityGrade('Boa', 'good');
    if (score >= 50) return const SecurityGrade('Atenção', 'attention');
    return const SecurityGrade('Crítica', 'critical');
  }
}

class SecurityAudit {
  const SecurityAudit({
    required this.score,
    required this.grade,
    required this.issues,
    required this.recommendations,
    required this.networkSsid,
    required this.createdAt,
    this.gatewayScanPerformed = false,
    this.unknownDevices = 0,
    this.summary = '',
  });

  final int score;
  final SecurityGrade grade;
  final List<SecurityIssue> issues;
  final List<String> recommendations;
  final String networkSsid;
  final DateTime createdAt;
  final bool gatewayScanPerformed;
  final int unknownDevices;
  final String summary;

  int get criticalCount =>
      issues.where((e) => e.severity == SecuritySeverity.critical).length;
  int get highCount =>
      issues.where((e) => e.severity == SecuritySeverity.high).length;

  Map<String, dynamic> toJson() => {
    'score': score,
    'grade': grade.key,
    'gradeLabel': grade.label,
    'networkSsid': networkSsid,
    'createdAt': createdAt.toIso8601String(),
    'gatewayScanPerformed': gatewayScanPerformed,
    'unknownDevices': unknownDevices,
    'summary': summary,
    'issues': issues.map((e) => e.toJson()).toList(),
    'recommendations': recommendations,
  };
}

class GatewayProbeResult {
  const GatewayProbeResult({
    required this.gateway,
    required this.openPorts,
    required this.scannedAt,
  });

  final String gateway;
  final List<int> openPorts;
  final DateTime scannedAt;
}
