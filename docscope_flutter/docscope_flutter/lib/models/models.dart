// ── Data models matching backend API responses ──

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

int? _asNullableInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse(value.toString());
}

class LoginResponse {
  final String accessToken;
  final String? refreshToken;
  final String tokenType;
  final String role;
  final String department;
  final int? companyId;
  final String? companyName;

  LoginResponse({
    required this.accessToken,
    this.refreshToken,
    required this.tokenType,
    required this.role,
    required this.department,
    this.companyId,
    this.companyName,
  });

  factory LoginResponse.fromJson(Map<String, dynamic> json) {
    return LoginResponse(
      accessToken: json['access_token'] ?? '',
      refreshToken: json['refresh_token'],
      tokenType: json['token_type'] ?? 'bearer',
      role: json['role'] ?? '',
      department: json['department'] ?? '',
      companyId: _asNullableInt(json['company_id']),
      companyName: json['company_name'],
    );
  }
}

class SourceChunk {
  final String text;
  final int? docId;
  final int chunkIndex;
  final String? filename;
  final String? departmentName;

  SourceChunk({
    required this.text,
    this.docId,
    required this.chunkIndex,
    this.filename,
    this.departmentName,
  });

  factory SourceChunk.fromDynamic(dynamic item) {
    if (item is String) {
      return SourceChunk(text: item, chunkIndex: 0);
    }
    if (item is Map<String, dynamic>) {
      return SourceChunk(
        text: item['text'] ?? '',
        docId: _asNullableInt(item['doc_id']),
        chunkIndex: _asInt(item['chunk_index']),
        filename: item['filename'],
        departmentName: item['department_name'],
      );
    }
    return SourceChunk(text: item.toString(), chunkIndex: 0);
  }
}

class DocumentViewData {
  final int docId;
  final String filename;
  final int deptId;
  final String departmentName;
  final int chunkCount;
  final String? uploadedAt;
  final List<SourceChunk> chunks;
  final String fullText;

  DocumentViewData({
    required this.docId,
    required this.filename,
    required this.deptId,
    required this.departmentName,
    required this.chunkCount,
    this.uploadedAt,
    required this.chunks,
    required this.fullText,
  });

  factory DocumentViewData.fromJson(Map<String, dynamic> json) {
    final rawChunks = json['chunks'] as List<dynamic>? ?? [];
    return DocumentViewData(
      docId: _asInt(json['doc_id']),
      filename: json['filename'] ?? 'Document',
      deptId: _asInt(json['dept_id']),
      departmentName: json['department_name'] ?? '',
      chunkCount: _asInt(json['chunk_count']),
      uploadedAt: json['uploaded_at'],
      chunks: rawChunks.map((c) => SourceChunk.fromDynamic(c)).toList(),
      fullText: json['full_text'] ?? '',
    );
  }
}

class QueryResult {
  final String answer;
  final int riskScore;
  final double faithfulnessScore;
  final List<SourceChunk> sourceChunks;
  final bool wasBlocked;

  QueryResult({
    required this.answer,
    required this.riskScore,
    required this.faithfulnessScore,
    required this.sourceChunks,
    required this.wasBlocked,
  });

  factory QueryResult.fromJson(Map<String, dynamic> json) {
    final rawSources = json['source_chunks'] as List<dynamic>? ?? [];
    return QueryResult(
      answer: json['answer'] ?? '',
      riskScore: _asInt(json['risk_score']),
      faithfulnessScore: (json['faithfulness_score'] as num? ?? 0).toDouble(),
      sourceChunks: rawSources.map((item) => SourceChunk.fromDynamic(item)).toList(),
      wasBlocked: json['was_blocked'] ?? false,
    );
  }
}

class QueryHistory {
  final int id;
  final String queryText;
  final int riskScore;
  final bool wasBlocked;
  final double? faithfulnessScore;
  final bool? isFlagged;
  final String? answer;
  final String? createdAt;

  QueryHistory({
    required this.id,
    required this.queryText,
    required this.riskScore,
    required this.wasBlocked,
    this.faithfulnessScore,
    this.isFlagged,
    this.answer,
    this.createdAt,
  });

  factory QueryHistory.fromJson(Map<String, dynamic> json) {
    return QueryHistory(
      id: _asInt(json['query_id'] ?? json['id']),
      queryText: json['query_text'] ?? '',
      riskScore: _asInt(json['risk_score']),
      wasBlocked: json['was_blocked'] ?? false,
      faithfulnessScore: (json['faithfulness_score'] as num?)?.toDouble(),
      isFlagged: json['is_flagged'],
      answer: json['answer'] ?? json['response_text'],
      createdAt: json['created_at'],
    );
  }
}

class DashboardStats {
  final String? companyName;
  final int totalUsers;
  final int totalDocuments;
  final int totalQueries;
  final int blockedQueries;
  final int flaggedResponses;
  final int activeAlerts;

  DashboardStats({
    this.companyName,
    required this.totalUsers,
    required this.totalDocuments,
    required this.totalQueries,
    required this.blockedQueries,
    required this.flaggedResponses,
    required this.activeAlerts,
  });

  factory DashboardStats.fromJson(Map<String, dynamic> json) {
    return DashboardStats(
      companyName: json['company_name'],
      totalUsers: _asInt(json['total_users']),
      totalDocuments: _asInt(json['total_documents']),
      totalQueries: _asInt(json['total_queries']),
      blockedQueries: _asInt(json['blocked_queries']),
      flaggedResponses: _asInt(json['flagged_responses']),
      activeAlerts: _asInt(json['active_alerts']),
    );
  }
}

class OwnerOverviewStats {
  final int totalCompanies;
  final int activeCompanies;
  final int suspendedCompanies;
  final int totalUsers;
  final int totalDocuments;
  final int totalQueries;
  final int totalBlocked;
  final int totalAlerts;

  OwnerOverviewStats({
    required this.totalCompanies,
    required this.activeCompanies,
    required this.suspendedCompanies,
    required this.totalUsers,
    required this.totalDocuments,
    required this.totalQueries,
    required this.totalBlocked,
    required this.totalAlerts,
  });

  factory OwnerOverviewStats.fromJson(Map<String, dynamic> json) {
    return OwnerOverviewStats(
      totalCompanies: _asInt(json['total_companies']),
      activeCompanies: _asInt(json['active_companies']),
      suspendedCompanies: _asInt(json['suspended_companies']),
      totalUsers: _asInt(json['total_users']),
      totalDocuments: _asInt(json['total_documents']),
      totalQueries: _asInt(json['total_queries']),
      totalBlocked: _asInt(json['total_blocked']),
      totalAlerts: _asInt(json['total_alerts']),
    );
  }
}

class CompanyTenant {
  final int companyId;
  final String name;
  final String code;
  final String? domain;
  final String planTier;
  final bool isActive;
  final int totalDepartments;
  final int totalUsers;
  final int totalDocuments;
  final String? createdAt;

  CompanyTenant({
    required this.companyId,
    required this.name,
    required this.code,
    this.domain,
    required this.planTier,
    required this.isActive,
    required this.totalDepartments,
    required this.totalUsers,
    required this.totalDocuments,
    this.createdAt,
  });

  factory CompanyTenant.fromJson(Map<String, dynamic> json) {
    return CompanyTenant(
      companyId: _asInt(json['company_id']),
      name: json['name'] ?? '',
      code: json['code'] ?? '',
      domain: json['domain'],
      planTier: json['plan_tier'] ?? 'Business',
      isActive: json['is_active'] ?? true,
      totalDepartments: _asInt(json['total_departments']),
      totalUsers: _asInt(json['total_users']),
      totalDocuments: _asInt(json['total_documents']),
      createdAt: json['created_at'],
    );
  }
}

class AppUser {
  final int userId;
  final String username;
  final String role;
  final int? deptId;
  final String? deptName;
  final int? companyId;
  final String? companyName;
  final bool isActive;
  final String? createdAt;

  AppUser({
    required this.userId,
    required this.username,
    required this.role,
    this.deptId,
    this.deptName,
    this.companyId,
    this.companyName,
    required this.isActive,
    this.createdAt,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      userId: _asInt(json['user_id']),
      username: json['username'] ?? '',
      role: json['role'] ?? '',
      deptId: _asNullableInt(json['dept_id']),
      deptName: json['dept_name'] ?? json['department_name'],
      companyId: _asNullableInt(json['company_id']),
      companyName: json['company_name'],
      isActive: json['is_active'] ?? true,
      createdAt: json['created_at'],
    );
  }
}

class Department {
  final int deptId;
  final String deptName;
  final String collectionName;

  Department({
    required this.deptId,
    required this.deptName,
    required this.collectionName,
  });

  factory Department.fromJson(Map<String, dynamic> json) {
    return Department(
      deptId: _asInt(json['dept_id']),
      deptName: json['dept_name'] ?? '',
      collectionName: json['collection_name'] ?? '',
    );
  }
}

class SecurityAlert {
  final int alertId;
  final int userId;
  final String? username;
  final String alertType;
  final String message;
  final bool isResolved;
  final String? createdAt;

  SecurityAlert({
    required this.alertId,
    required this.userId,
    this.username,
    required this.alertType,
    required this.message,
    required this.isResolved,
    this.createdAt,
  });

  factory SecurityAlert.fromJson(Map<String, dynamic> json) {
    return SecurityAlert(
      alertId: _asInt(json['alert_id']),
      userId: _asInt(json['user_id']),
      username: json['username'],
      alertType: json['alert_type'] ?? '',
      message: json['message'] ?? '',
      isResolved: json['is_resolved'] ?? false,
      createdAt: json['created_at'],
    );
  }
}

class AuditLog {
  // Matches backend AuditLogOut schema exactly
  final int queryId;
  final String? username;
  final String queryText;
  final double? riskScore;
  final bool wasBlocked;
  final String? responseText;
  final double? faithfulnessScore;
  final String? createdAt;

  AuditLog({
    required this.queryId,
    this.username,
    required this.queryText,
    this.riskScore,
    required this.wasBlocked,
    this.responseText,
    this.faithfulnessScore,
    this.createdAt,
  });

  factory AuditLog.fromJson(Map<String, dynamic> json) {
    return AuditLog(
      queryId: _asInt(json['query_id']),
      username: json['username'],
      queryText: json['query_text'] ?? '',
      riskScore: (json['risk_score'] as num?)?.toDouble(),
      wasBlocked: json['was_blocked'] ?? false,
      responseText: json['response_text'],
      faithfulnessScore: (json['faithfulness_score'] as num?)?.toDouble(),
      createdAt: json['timestamp']?.toString() ?? json['created_at'],
    );
  }
}

class DocInfo {
  final int docId;
  final String filename;
  final int deptId;
  final String? deptName;
  final String? uploadedAt;
  final String status;       // processing | ready | failed
  final int chunkCount;
  final String? errorMessage;

  DocInfo({
    required this.docId,
    required this.filename,
    required this.deptId,
    this.deptName,
    this.uploadedAt,
    this.status = 'ready',
    this.chunkCount = 0,
    this.errorMessage,
  });

  factory DocInfo.fromJson(Map<String, dynamic> json) {
    return DocInfo(
      docId: _asInt(json['doc_id'] ?? json['id']),
      filename: json['filename'] ?? json['file_name'] ?? '',
      deptId: _asInt(json['dept_id']),
      deptName: json['dept_name'] ?? json['department_name'],
      uploadedAt: json['uploaded_at'] ?? json['created_at'],
      status: json['status'] ?? 'ready',
      chunkCount: _asInt(json['chunk_count']),
      errorMessage: json['error_message'],
    );
  }
}

class ChatSessionSummary {
  final int sessionId;
  final String title;
  final String? createdAt;
  final String? updatedAt;
  final int messageCount;

  ChatSessionSummary({
    required this.sessionId,
    required this.title,
    this.createdAt,
    this.updatedAt,
    required this.messageCount,
  });

  factory ChatSessionSummary.fromJson(Map<String, dynamic> json) {
    return ChatSessionSummary(
      sessionId: _asInt(json['session_id']),
      title: json['title'] ?? 'New Conversation',
      createdAt: json['created_at'],
      updatedAt: json['updated_at'],
      messageCount: _asInt(json['message_count']),
    );
  }
}

class ChatMessageItem {
  final int messageId;
  final String role;
  final String content;
  final int? riskScore;
  final double? faithfulnessScore;
  final List<SourceChunk> sourceChunks;
  final String? createdAt;

  ChatMessageItem({
    required this.messageId,
    required this.role,
    required this.content,
    this.riskScore,
    this.faithfulnessScore,
    required this.sourceChunks,
    this.createdAt,
  });

  factory ChatMessageItem.fromJson(Map<String, dynamic> json) {
    final rawChunks = json['source_chunks'] as List<dynamic>? ?? [];
    return ChatMessageItem(
      messageId: _asInt(json['message_id']),
      role: json['role'] ?? 'user',
      content: json['content'] ?? '',
      riskScore: _asNullableInt(json['risk_score']),
      faithfulnessScore: (json['faithfulness_score'] as num?)?.toDouble(),
      sourceChunks: rawChunks.map((c) => SourceChunk.fromDynamic(c)).toList(),
      createdAt: json['created_at'],
    );
  }
}

class ChatSessionDetail {
  final int sessionId;
  final String title;
  final String? createdAt;
  final String? updatedAt;
  final List<ChatMessageItem> messages;

  ChatSessionDetail({
    required this.sessionId,
    required this.title,
    this.createdAt,
    this.updatedAt,
    required this.messages,
  });

  factory ChatSessionDetail.fromJson(Map<String, dynamic> json) {
    final rawMessages = json['messages'] as List<dynamic>? ?? [];
    return ChatSessionDetail(
      sessionId: _asInt(json['session_id']),
      title: json['title'] ?? 'Conversation',
      createdAt: json['created_at'],
      updatedAt: json['updated_at'],
      messages: rawMessages.map((m) => ChatMessageItem.fromJson(m)).toList(),
    );
  }
}
