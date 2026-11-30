import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';

class UploadFileInfo {
  final List<int> bytes;
  final String name;

  UploadFileInfo({required this.bytes, required this.name});
}

class ApiService {
  static String? _customBaseUrl;
  static const String _defaultMobileBaseUrl = 'http://localhost:8080';

  // Web connects to same origin (serve.py reverse proxies to backend :8080).
  // Mobile/desktop reads configured server address from SharedPreferences,
  // defaulting to http://localhost:8080 (works out of the box with `adb reverse`).
  static String get baseUrl {
    if (kIsWeb) {
      return Uri.base.origin;
    }
    final custom = _customBaseUrl?.trim();
    if (custom != null && custom.isNotEmpty) {
      return custom;
    }
    return _defaultMobileBaseUrl;
  }

  static bool get hasValidBaseUrl {
    if (kIsWeb) return true;
    return baseUrl.isNotEmpty;
  }

  static Future<void> setBaseUrl(String url) async {
    String normalized = url.trim();
    while (normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    _customBaseUrl = normalized;
    final prefs = await SharedPreferences.getInstance();
    if (normalized.isEmpty) {
      await prefs.remove('custom_base_url');
    } else {
      await prefs.setString('custom_base_url', normalized);
    }
  }

  static void _assertBaseUrl() {
    if (!kIsWeb && baseUrl.isEmpty) {
      throw Exception('Enter server address first');
    }
  }

  static String? _token;
  static String? _refreshToken;
  static String? _role;
  static String? _department;
  static String? _username;
  static int? _companyId;
  static String? _companyName;

  // ── Auth ──
  static Future<LoginResponse> login(String username, String password) async {
    _assertBaseUrl();
    final response = await http.post(
      Uri.parse('$baseUrl/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'username': username, 'password': password}),
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) {
      final data = LoginResponse.fromJson(jsonDecode(response.body));
      _token = data.accessToken;
      _refreshToken = data.refreshToken;
      _role = data.role;
      _department = data.department;
      _username = username;
      _companyId = data.companyId;
      _companyName = data.companyName;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('token', _token!);
      if (_refreshToken != null) {
        await prefs.setString('refreshToken', _refreshToken!);
      }
      await prefs.setString('role', _role!);
      await prefs.setString('department', _department!);
      await prefs.setString('username', _username!);
      if (_companyId != null) {
        await prefs.setInt('companyId', _companyId!);
      } else {
        await prefs.remove('companyId');
      }
      if (_companyName != null) {
        await prefs.setString('companyName', _companyName!);
      } else {
        await prefs.remove('companyName');
      }

      return data;
    } else {
      final body = jsonDecode(response.body);
      throw Exception(body['detail'] ?? 'Login failed');
    }
  }

  static Future<void> loadSession() async {
    final prefs = await SharedPreferences.getInstance();
    _customBaseUrl = prefs.getString('custom_base_url');
    _token = prefs.getString('token');
    _refreshToken = prefs.getString('refreshToken');
    _role = prefs.getString('role');
    _department = prefs.getString('department');
    _username = prefs.getString('username');
    _companyId = prefs.getInt('companyId');
    _companyName = prefs.getString('companyName');
  }

  static Future<void> logout() async {
    _token = null;
    _refreshToken = null;
    _role = null;
    _department = null;
    _username = null;
    _companyId = null;
    _companyName = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
    await prefs.remove('refreshToken');
    await prefs.remove('role');
    await prefs.remove('department');
    await prefs.remove('username');
    await prefs.remove('companyId');
    await prefs.remove('companyName');
  }

  static Future<void> changePassword(String oldPassword, String newPassword) async {
    _assertBaseUrl();
    final response = await _sendWithAuth(() => http.post(
          Uri.parse('$baseUrl/auth/change-password'),
          headers: _authHeaders,
          body: jsonEncode({
            'old_password': oldPassword,
            'new_password': newPassword,
          }),
        ));
    if (response.statusCode != 200) {
      String detail = 'Failed to change password';
      try {
        final body = jsonDecode(response.body);
        if (body is Map && body['detail'] != null) {
          detail = body['detail'].toString();
        }
      } catch (_) {}
      throw Exception(detail);
    }
  }

  static Future<bool> refreshToken() async {
    if (_refreshToken == null) return false;
    _assertBaseUrl();
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/auth/refresh'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'refresh_token': _refreshToken}),
      );

      if (response.statusCode == 200) {
        final data = LoginResponse.fromJson(jsonDecode(response.body));
        _token = data.accessToken;
        if (data.refreshToken != null) {
          _refreshToken = data.refreshToken;
        }
        _role = data.role;
        _department = data.department;
        _companyId = data.companyId;
        _companyName = data.companyName;

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token', _token!);
        if (_refreshToken != null) {
          await prefs.setString('refreshToken', _refreshToken!);
        }
        await prefs.setString('role', _role!);
        await prefs.setString('department', _department!);
        if (_companyId != null) {
          await prefs.setInt('companyId', _companyId!);
        }
        if (_companyName != null) {
          await prefs.setString('companyName', _companyName!);
        }
        return true;
      } else {
        await logout();
        return false;
      }
    } catch (_) {
      return false;
    }
  }

  static bool get isLoggedIn => _token != null;
  static bool get isOwner => _role == 'owner';
  static bool get isAdmin => _role == 'admin';
  static bool get isCompanyAdmin =>
      isAdmin && (_department == null || _department!.isEmpty || _department == 'General');
  static bool get isEmployee => !isOwner && !isAdmin;
  static String get role => _role ?? '';
  static String get department => _department ?? '';
  static String get username => _username ?? '';
  static int? get companyId => _companyId;
  static String get companyName => _companyName ?? (isOwner ? 'DocScope Global Platform' : 'Apex Technologies');

  static Map<String, String> get _authHeaders => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_token',
      };


  static Future<http.Response> _sendWithAuth(
    Future<http.Response> Function() requestFn,
  ) async {
    var response = await requestFn();
    if (response.statusCode == 401 && _refreshToken != null) {
      final refreshed = await refreshToken();
      if (refreshed) {
        response = await requestFn();
      }
    }
    return response;
  }

  // ── Query ──
  /// Non-streaming query — used as fallback if stream fails.
  /// 120s timeout: LLM on CPU can take 30–90s for a full answer.
  static Future<QueryResult> askQuestion(String queryText, {int? sessionId, int? docId}) async {
    final payload = <String, dynamic>{'query_text': queryText};
    if (sessionId != null) payload['session_id'] = sessionId;
    if (docId != null) payload['doc_id'] = docId;

    final client = http.Client();
    try {
      var request = http.Request('POST', Uri.parse('$baseUrl/query/'))
        ..headers.addAll(_authHeaders)
        ..body = jsonEncode(payload);

      // 300s timeout — CPU inference can be slow
      final streamedResponse = await client.send(request).timeout(
        const Duration(seconds: 300),
        onTimeout: () => throw TimeoutException(
          'The AI model took too long to respond. Please try a shorter question.',
        ),
      );

      if (streamedResponse.statusCode == 401 && _refreshToken != null) {
        final refreshed = await refreshToken();
        if (refreshed) {
          request = http.Request('POST', Uri.parse('$baseUrl/query/'))
            ..headers.addAll(_authHeaders)
            ..body = jsonEncode(payload);
          final retried = await client.send(request).timeout(const Duration(seconds: 300));
          final body = await retried.stream.bytesToString();
          if (retried.statusCode == 200) {
            return QueryResult.fromJson(jsonDecode(body));
          }
          throw Exception('Query failed: ${retried.statusCode}');
        }
      }

      final responseBody = await streamedResponse.stream.bytesToString();
      if (streamedResponse.statusCode == 200) {
        return QueryResult.fromJson(jsonDecode(responseBody));
      } else if (streamedResponse.statusCode == 429) {
        throw Exception('Too many requests. Please wait a moment and try again.');
      } else {
        throw Exception('Query failed: ${streamedResponse.statusCode}');
      }
    } on TimeoutException {
      rethrow;
    } finally {
      client.close();
    }
  }

  static http.Client? _activeStreamClient;

  /// Cancels any in-flight SSE query stream immediately.
  static void cancelActiveStream() {
    _activeStreamClient?.close();
    _activeStreamClient = null;
  }

  /// Streaming query with Server-Sent Events (SSE) and conversational memory.
  static Stream<Map<String, dynamic>> askQuestionStream(String queryText, {int? sessionId, int? docId}) async* {
    final client = http.Client();
    _activeStreamClient = client;
    try {
      final payload = <String, dynamic>{'query_text': queryText};
      if (sessionId != null) payload['session_id'] = sessionId;
      if (docId != null) payload['doc_id'] = docId;

      var req = http.Request('POST', Uri.parse('$baseUrl/query/stream'))
        ..headers.addAll(_authHeaders)
        ..headers['Accept'] = 'text/event-stream'
        ..headers['Cache-Control'] = 'no-cache'
        ..body = jsonEncode(payload);

      // 300s to get the first SSE event — Ollama cold start / long prompt eval on CPU
      var streamedResponse = await client.send(req).timeout(
        const Duration(seconds: 300),
        onTimeout: () => throw TimeoutException('The AI model took too long to respond. Please try again.'),
      );

      if (streamedResponse.statusCode == 401 && _refreshToken != null) {
        final refreshed = await refreshToken();
        if (refreshed) {
          req = http.Request('POST', Uri.parse('$baseUrl/query/stream'))
            ..headers.addAll(_authHeaders)
            ..body = jsonEncode(payload);
          streamedResponse = await client.send(req).timeout(const Duration(seconds: 300));
        }
      }

      if (streamedResponse.statusCode == 429) {
        throw Exception('Too many requests. Please wait a moment and try again.');
      }

      if (streamedResponse.statusCode != 200) {
        final errorBody = await streamedResponse.stream.bytesToString();
        throw Exception('Query stream failed (${streamedResponse.statusCode}): $errorBody');
      }

      final lines = streamedResponse.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter());

      await for (final line in lines) {
        final trimmed = line.trim();
        if (trimmed.startsWith('data:')) {
          final jsonStr = trimmed.substring(5).trim();
          if (jsonStr.isNotEmpty) {
            try {
              final data = jsonDecode(jsonStr);
              if (data is Map<String, dynamic>) {
                yield data;
              }
            } catch (_) {
              // skip unparseable SSE lines
            }
          }
        }
      }
    } finally {
      if (identical(_activeStreamClient, client)) {
        _activeStreamClient = null;
      }
      client.close();
    }
  }

  // ── Multi-Turn Chat Sessions ──
  static Future<List<ChatSessionSummary>> getChatSessions() async {
    final response = await _sendWithAuth(() => http.get(
      Uri.parse('$baseUrl/chat/sessions'),
      headers: _authHeaders,
    ));

    if (response.statusCode == 200) {
      final List data = jsonDecode(response.body);
      return data.map((e) => ChatSessionSummary.fromJson(e)).toList();
    } else {
      throw Exception('Failed to load chat sessions');
    }
  }

  static Future<ChatSessionSummary> createChatSession([String? title]) async {
    final response = await _sendWithAuth(() => http.post(
      Uri.parse('$baseUrl/chat/sessions'),
      headers: _authHeaders,
      body: jsonEncode({'title': title ?? 'New Conversation'}),
    ));

    if (response.statusCode == 200) {
      return ChatSessionSummary.fromJson(jsonDecode(response.body));
    } else {
      throw Exception('Failed to create new conversation');
    }
  }

  static Future<ChatSessionDetail> getChatSession(int sessionId) async {
    final response = await _sendWithAuth(() => http.get(
      Uri.parse('$baseUrl/chat/sessions/$sessionId'),
      headers: _authHeaders,
    ));

    if (response.statusCode == 200) {
      return ChatSessionDetail.fromJson(jsonDecode(response.body));
    } else {
      throw Exception('Failed to load conversation history');
    }
  }

  static Future<void> renameChatSession(int sessionId, String newTitle) async {
    final response = await _sendWithAuth(() => http.patch(
      Uri.parse('$baseUrl/chat/sessions/$sessionId'),
      headers: _authHeaders,
      body: jsonEncode({'title': newTitle}),
    ));

    if (response.statusCode != 200) {
      throw Exception('Failed to rename conversation');
    }
  }

  static Future<void> deleteChatSession(int sessionId) async {
    final response = await _sendWithAuth(() => http.delete(
      Uri.parse('$baseUrl/chat/sessions/$sessionId'),
      headers: _authHeaders,
    ));

    if (response.statusCode != 200) {
      throw Exception('Failed to delete conversation');
    }
  }

  static Future<List<QueryHistory>> getQueryHistory() async {
    final response = await _sendWithAuth(() => http.get(
      Uri.parse('$baseUrl/query/history'),
      headers: _authHeaders,
    ));

    if (response.statusCode == 200) {
      final List data = jsonDecode(response.body);
      return data.map((e) => QueryHistory.fromJson(e)).toList();
    } else {
      throw Exception('Failed to load history');
    }
  }

  static Future<DocumentViewData> getDocumentView(int docId) async {
    final response = await _sendWithAuth(() => http.get(
      Uri.parse('$baseUrl/query/documents/$docId/view'),
      headers: _authHeaders,
    ));

    if (response.statusCode == 200) {
      return DocumentViewData.fromJson(jsonDecode(response.body));
    } else {
      try {
        final body = jsonDecode(response.body);
        throw Exception(body['detail'] ?? 'Failed to load document');
      } catch (e) {
        throw Exception('Failed to load document (${response.statusCode})');
      }
    }
  }

  static Future<Map<String, dynamic>> summarizeDocument(int docId) async {
    final response = await _sendWithAuth(() => http.post(
      Uri.parse('$baseUrl/query/documents/$docId/summarize'),
      headers: _authHeaders,
    ));

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      try {
        final body = jsonDecode(response.body);
        throw Exception(body['detail'] ?? 'Failed to summarize document');
      } catch (e) {
        throw Exception('Failed to summarize document (${response.statusCode})');
      }
    }
  }

  static Future<List<DocInfo>> getAccessibleDocuments() async {
    final response = await _sendWithAuth(() => http.get(
      Uri.parse('$baseUrl/query/documents'),
      headers: _authHeaders,
    ));

    if (response.statusCode == 200) {
      final List data = jsonDecode(response.body);
      return data.map((e) => DocInfo.fromJson(e)).toList();
    } else {
      throw Exception('Failed to load accessible documents');
    }
  }

  static String getAuditLogsCsvUrl() {
    return '$baseUrl/admin/audit-logs/export-csv?token=$_token';
  }

  static String getAuditLogsReportUrl() {
    return '$baseUrl/admin/audit-logs/export-report?token=$_token';
  }

  // ── Admin: Dashboard ──
  static Future<DashboardStats> getDashboardStats() async {
    final response = await _sendWithAuth(() => http.get(
      Uri.parse('$baseUrl/admin/dashboard'),
      headers: _authHeaders,
    ));

    if (response.statusCode == 200) {
      return DashboardStats.fromJson(jsonDecode(response.body));
    } else {
      throw Exception('Failed to load dashboard');
    }
  }

  // ── Admin: Users ──
  static Future<List<AppUser>> getUsers() async {
    final response = await _sendWithAuth(() => http.get(
      Uri.parse('$baseUrl/admin/users'),
      headers: _authHeaders,
    ));

    if (response.statusCode == 200) {
      final List data = jsonDecode(response.body);
      return data.map((e) => AppUser.fromJson(e)).toList();
    } else {
      throw Exception('Failed to load users');
    }
  }

  static Future<void> createUser({
    required String username,
    required String password,
    required String role,
    required int deptId,
  }) async {
    final response = await _sendWithAuth(() => http.post(
      Uri.parse('$baseUrl/admin/users'),
      headers: _authHeaders,
      body: jsonEncode({
        'username': username,
        'password': password,
        'role': role,
        'dept_id': deptId,
      }),
    ));

    if (response.statusCode != 200 && response.statusCode != 201) {
      final body = jsonDecode(response.body);
      throw Exception(body['detail'] ?? 'Failed to create user');
    }
  }

  static Future<void> deactivateUser(int userId) async {
    final response = await _sendWithAuth(() => http.patch(
      Uri.parse('$baseUrl/admin/users/$userId/deactivate'),
      headers: _authHeaders,
    ));

    if (response.statusCode != 200) {
      throw Exception('Failed to deactivate user');
    }
  }

  static Future<void> activateUser(int userId) async {
    final response = await _sendWithAuth(() => http.patch(
      Uri.parse('$baseUrl/admin/users/$userId/activate'),
      headers: _authHeaders,
    ));

    if (response.statusCode != 200) {
      throw Exception('Failed to activate user');
    }
  }

  // ── Admin: Departments ──
  static Future<List<Department>> getDepartments() async {
    final response = await _sendWithAuth(() => http.get(
      Uri.parse('$baseUrl/admin/departments'),
      headers: _authHeaders,
    ));

    if (response.statusCode == 200) {
      final List data = jsonDecode(response.body);
      return data.map((e) => Department.fromJson(e)).toList();
    } else {
      throw Exception('Failed to load departments');
    }
  }

  // ── Admin: Documents ──
  static Future<List<DocInfo>> getDocuments() async {
    final response = await _sendWithAuth(() => http.get(
      Uri.parse('$baseUrl/admin/documents'),
      headers: _authHeaders,
    ));

    if (response.statusCode == 200) {
      final List data = jsonDecode(response.body);
      return data.map((e) => DocInfo.fromJson(e)).toList();
    } else {
      throw Exception('Failed to load documents');
    }
  }

  static Future<Map<String, dynamic>> uploadDocument({
    required List<int> fileBytes,
    required String fileName,
    required int deptId,
  }) async {
    var request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/admin/upload'),
    );
    request.headers['Authorization'] = 'Bearer $_token';
    request.fields['dept_id'] = deptId.toString();
    request.files.add(http.MultipartFile.fromBytes(
      'file',
      fileBytes,
      filename: fileName,
    ));

    var streamed = await request.send();
    if (streamed.statusCode == 401 && _refreshToken != null) {
      final refreshed = await refreshToken();
      if (refreshed) {
        request = http.MultipartRequest(
          'POST',
          Uri.parse('$baseUrl/admin/upload'),
        );
        request.headers['Authorization'] = 'Bearer $_token';
        request.fields['dept_id'] = deptId.toString();
        request.files.add(http.MultipartFile.fromBytes(
          'file',
          fileBytes,
          filename: fileName,
        ));
        streamed = await request.send();
      }
    }

    final resp = await http.Response.fromStream(streamed);
    // 200 (sync) or 202 (async queued) are both success
    if (resp.statusCode == 200 || resp.statusCode == 201 || resp.statusCode == 202) {
      return jsonDecode(resp.body) as Map<String, dynamic>;
    } else {
      final body = jsonDecode(resp.body);
      throw Exception(body['detail'] ?? 'Upload failed: ${resp.statusCode}');
    }
  }

  static Future<Map<String, dynamic>> uploadMultipleDocuments({
    required List<UploadFileInfo> files,
    required int deptId,
  }) async {
    var request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/admin/upload-multiple'),
    );
    request.headers['Authorization'] = 'Bearer $_token';
    request.fields['dept_id'] = deptId.toString();

    for (final f in files) {
      request.files.add(http.MultipartFile.fromBytes(
        'files',
        f.bytes,
        filename: f.name,
      ));
    }

    var streamed = await request.send();
    if (streamed.statusCode == 401 && _refreshToken != null) {
      final refreshed = await refreshToken();
      if (refreshed) {
        request = http.MultipartRequest(
          'POST',
          Uri.parse('$baseUrl/admin/upload-multiple'),
        );
        request.headers['Authorization'] = 'Bearer $_token';
        request.fields['dept_id'] = deptId.toString();
        for (final f in files) {
          request.files.add(http.MultipartFile.fromBytes(
            'files',
            f.bytes,
            filename: f.name,
          ));
        }
        streamed = await request.send();
      }
    }

    final resp = await http.Response.fromStream(streamed);
    if (resp.statusCode == 200 || resp.statusCode == 201 || resp.statusCode == 202) {
      return jsonDecode(resp.body) as Map<String, dynamic>;
    } else {
      final body = jsonDecode(resp.body);
      throw Exception(body['detail'] ?? 'Multi-upload failed: ${resp.statusCode}');
    }
  }

  /// Poll upload status for a single doc (async processing)
  static Future<Map<String, dynamic>> getUploadStatus(int docId) async {
    final response = await _sendWithAuth(() => http.get(
      Uri.parse('$baseUrl/admin/upload/status/$docId'),
      headers: _authHeaders,
    ));
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception('Failed to get upload status');
    }
  }

  static Future<void> deleteDocument(int docId) async {
    final response = await _sendWithAuth(() => http.delete(
      Uri.parse('$baseUrl/admin/documents/$docId'),
      headers: _authHeaders,
    ));

    if (response.statusCode != 200) {
      final body = jsonDecode(response.body);
      throw Exception(body['detail'] ?? 'Failed to delete document');
    }
  }

  // ── Admin: Alerts ──
  static Future<List<SecurityAlert>> getAlerts() async {
    final response = await _sendWithAuth(() => http.get(
      Uri.parse('$baseUrl/admin/alerts'),
      headers: _authHeaders,
    ));

    if (response.statusCode == 200) {
      final List data = jsonDecode(response.body);
      return data.map((e) => SecurityAlert.fromJson(e)).toList();
    } else {
      throw Exception('Failed to load alerts');
    }
  }

  static Future<void> resolveAlert(int alertId) async {
    final response = await _sendWithAuth(() => http.patch(
      Uri.parse('$baseUrl/admin/alerts/$alertId/resolve'),
      headers: _authHeaders,
    ));

    if (response.statusCode != 200) {
      throw Exception('Failed to resolve alert');
    }
  }

  static Future<Map<String, dynamic>> simulateRedTeamAttacks() async {
    final response = await _sendWithAuth(() => http.post(
      Uri.parse('$baseUrl/admin/security/simulate-attacks'),
      headers: _authHeaders,
    ));

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception('Red-team simulation failed (${response.statusCode})');
    }
  }

  // ── Admin: Audit Logs ──
  static Future<List<AuditLog>> getAuditLogs() async {
    final response = await _sendWithAuth(() => http.get(
      Uri.parse('$baseUrl/admin/audit-logs'),
      headers: _authHeaders,
    ));

    if (response.statusCode == 200) {
      final List data = jsonDecode(response.body);
      return data.map((e) => AuditLog.fromJson(e)).toList();
    } else {
      throw Exception('Failed to load audit logs');
    }
  }

  // ── Platform Owner (Faizan) Endpoints ──

  static Future<OwnerOverviewStats> getOwnerOverview() async {
    final response = await _sendWithAuth(() => http.get(
      Uri.parse('$baseUrl/owner/overview'),
      headers: _authHeaders,
    ));

    if (response.statusCode == 200) {
      return OwnerOverviewStats.fromJson(jsonDecode(response.body));
    } else {
      final body = jsonDecode(response.body);
      throw Exception(body['detail'] ?? 'Failed to load platform overview');
    }
  }

  static Future<List<CompanyTenant>> getOwnerCompanies() async {
    final response = await _sendWithAuth(() => http.get(
      Uri.parse('$baseUrl/owner/companies'),
      headers: _authHeaders,
    ));

    if (response.statusCode == 200) {
      final List data = jsonDecode(response.body);
      return data.map((e) => CompanyTenant.fromJson(e)).toList();
    } else {
      final body = jsonDecode(response.body);
      throw Exception(body['detail'] ?? 'Failed to load companies');
    }
  }

  static Future<CompanyTenant> createCompany({
    required String name,
    required String code,
    String? domain,
    String planTier = 'Business',
    required String adminUsername,
    required String adminPassword,
    List<String>? initialDepartments,
  }) async {
    final response = await _sendWithAuth(() => http.post(
      Uri.parse('$baseUrl/owner/companies'),
      headers: _authHeaders,
      body: jsonEncode({
        'name': name,
        'code': code,
        'domain': domain,
        'plan_tier': planTier,
        'admin_username': adminUsername,
        'admin_password': adminPassword,
        'initial_departments': initialDepartments ?? ['Operations', 'Finance', 'HR'],
      }),
    ));

    if (response.statusCode == 201) {
      return CompanyTenant.fromJson(jsonDecode(response.body));
    } else {
      final body = jsonDecode(response.body);
      throw Exception(body['detail'] ?? 'Failed to create company');
    }
  }

  static Future<Map<String, dynamic>> toggleCompanyStatus(int companyId) async {
    final response = await _sendWithAuth(() => http.patch(
      Uri.parse('$baseUrl/owner/companies/$companyId/toggle-status'),
      headers: _authHeaders,
    ));

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      final body = jsonDecode(response.body);
      throw Exception(body['detail'] ?? 'Failed to toggle company status');
    }
  }

  static Future<Map<String, dynamic>> getCompanyDetails(int companyId) async {
    final response = await _sendWithAuth(() => http.get(
      Uri.parse('$baseUrl/owner/companies/$companyId/details'),
      headers: _authHeaders,
    ));

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      final body = jsonDecode(response.body);
      throw Exception(body['detail'] ?? 'Failed to load company details');
    }
  }

  static Future<List<AuditLog>> getOwnerAuditLogs() async {
    final response = await _sendWithAuth(() => http.get(
      Uri.parse('$baseUrl/owner/audit-logs'),
      headers: _authHeaders,
    ));

    if (response.statusCode == 200) {
      final List data = jsonDecode(response.body);
      return data.map((e) => AuditLog.fromJson(e)).toList();
    } else {
      throw Exception('Failed to load global audit logs');
    }
  }

  static Future<List<SecurityAlert>> getOwnerAlerts() async {
    final response = await _sendWithAuth(() => http.get(
      Uri.parse('$baseUrl/owner/alerts'),
      headers: _authHeaders,
    ));

    if (response.statusCode == 200) {
      final List data = jsonDecode(response.body);
      return data.map((e) => SecurityAlert.fromJson(e)).toList();
    } else {
      throw Exception('Failed to load global alerts');
    }
  }

  // ── Registration Request endpoints ──────────────────────────────────────

  /// Public — no auth needed
  static Future<Map<String, dynamic>> submitRegistration(Map<String, dynamic> body) async {
    final response = await http.post(
      Uri.parse('$baseUrl/owner/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    if (response.statusCode == 200 || response.statusCode == 201) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      final b = jsonDecode(response.body);
      throw Exception(b['detail'] ?? 'Registration failed');
    }
  }

  /// Owner only — list requests filtered by status
  static Future<List<dynamic>> getRegistrationRequests({String status = 'all'}) async {
    final response = await _sendWithAuth(() => http.get(
      Uri.parse('$baseUrl/owner/requests?status_filter=$status'),
      headers: _authHeaders,
    ));
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as List<dynamic>;
    } else {
      throw Exception('Failed to load requests');
    }
  }

  /// Owner only — approve a request and provision company with 1-click license & delivery
  static Future<Map<String, dynamic>> approveRequest(
    int requestId, {
    String? adminUsername,
    List<String>? depts,
    String? downloadLink,
    bool sendEmail = true,
    int daysValid = 365,
    int maxDocs = 1000,
    int maxUsers = 50,
  }) async {
    final response = await _sendWithAuth(() => http.post(
      Uri.parse('$baseUrl/owner/requests/$requestId/approve'),
      headers: _authHeaders,
      body: jsonEncode({
        if (adminUsername != null) 'admin_username': adminUsername,
        if (depts != null) 'initial_departments': depts,
        if (downloadLink != null) 'download_link': downloadLink,
        'send_email': sendEmail,
        'days_valid': daysValid,
        'max_docs': maxDocs,
        'max_users': maxUsers,
      }),
    ));
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      final b = jsonDecode(response.body);
      throw Exception(b['detail'] ?? 'Approval failed');
    }
  }

  /// Owner only — reject a request
  static Future<Map<String, dynamic>> rejectRequest(int requestId, String reason) async {
    final response = await _sendWithAuth(() => http.post(
      Uri.parse('$baseUrl/owner/requests/$requestId/reject'),
      headers: _authHeaders,
      body: jsonEncode({'reason': reason}),
    ));
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      final b = jsonDecode(response.body);
      throw Exception(b['detail'] ?? 'Rejection failed');
    }
  }

  // ── Commercial Licensing ──
  static Future<Map<String, dynamic>> getLicenseStatus() async {
    final response = await _sendWithAuth(() => http.get(
      Uri.parse('$baseUrl/admin/license/status'),
      headers: _authHeaders,
    ));
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      final b = jsonDecode(response.body);
      throw Exception(b['detail'] ?? 'Failed to fetch license status');
    }
  }

  static Future<Map<String, dynamic>> activateLicense(String licenseKey) async {
    final response = await _sendWithAuth(() => http.post(
      Uri.parse('$baseUrl/admin/license/activate'),
      headers: _authHeaders,
      body: jsonEncode({'license_key': licenseKey}),
    ));
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      final b = jsonDecode(response.body);
      throw Exception(b['detail'] ?? 'License activation failed');
    }
  }

  /// 1-Click Boardroom Demo Vault Seeder
  static Future<Map<String, dynamic>> seedDemoVault() async {
    final response = await _sendWithAuth(() => http.post(
      Uri.parse('$baseUrl/admin/seed-demo-vault'),
      headers: _authHeaders,
    ));
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      final b = jsonDecode(response.body);
      throw Exception(b['detail'] ?? 'Failed to seed demo vault');
    }
  }
}



