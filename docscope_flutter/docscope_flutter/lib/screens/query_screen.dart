import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api_service.dart';
import '../models/models.dart';
import '../widgets/theme.dart';
import '../widgets/document_viewer_dialog.dart';

class QueryScreen extends StatefulWidget {
  const QueryScreen({super.key});

  @override
  State<QueryScreen> createState() => _QueryScreenState();
}

class _QueryScreenState extends State<QueryScreen> with TickerProviderStateMixin {
  final _queryCtrl  = TextEditingController();
  final _scrollCtrl = ScrollController();
  bool _loading = false;
  bool _cancelledByUser = false;
  _ChatMessage? _activeStreamMsg;
  final List<_ChatMessage> _messages = [];

  late AnimationController _pulseCtrl;

  // ── Multi-turn chat session state ──
  List<ChatSessionSummary> _sessions = [];
  int? _activeSessionId;
  String _activeSessionTitle = 'New Conversation';
  bool _sessionsLoading = false;
  bool _sidebarOpen = false; // Default closed on mobile for full-width chat

  // ── Targeted Document Scope State ──
  List<DocInfo> _availableDocs = [];
  int? _selectedDocId;
  bool _docsLoading = false;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);

    _startNewChat();
    _loadSessions();
    _loadAccessibleDocs();
  }

  @override
  void dispose() {
    _queryCtrl.dispose();
    _scrollCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSessions({bool keepActive = false}) async {
    setState(() => _sessionsLoading = true);
    try {
      final list = await ApiService.getChatSessions();
      if (!mounted) return;
      setState(() {
        _sessions = list;
        _sessionsLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _sessionsLoading = false);
    }
  }

  Future<void> _loadAccessibleDocs() async {
    setState(() => _docsLoading = true);
    try {
      final list = await ApiService.getAccessibleDocuments();
      if (!mounted) return;
      setState(() {
        _availableDocs = list.where((d) => d.status == 'ready').toList();
        _docsLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _docsLoading = false);
    }
  }

  void _startNewChat() {
    setState(() {
      _activeSessionId = null;
      _activeSessionTitle = 'New Conversation';
      _messages.clear();
      _messages.add(_ChatMessage.system(
        ApiService.isCompanyAdmin
            ? 'Welcome to DocScope. As an **Administrator**, you have global clearance across all departmental document vaults (HR, Finance, IT, Legal). All queries are protected by prompt injection detection, faithfulness scoring, and conversational memory.'
            : 'Welcome to DocScope. Ask any question about your **${ApiService.department}** documents. All queries are protected by prompt injection detection, faithfulness scoring, and conversational memory.',
      ));
    });
  }

  Future<void> _selectSession(int sessionId) async {
    if (_activeSessionId == sessionId) return;
    setState(() {
      _loading = true;
      _activeSessionId = sessionId;
    });
    try {
      final detail = await ApiService.getChatSession(sessionId);
      if (!mounted) return;
      setState(() {
        _activeSessionTitle = detail.title;
        _messages.clear();
        if (detail.messages.isEmpty) {
          _messages.add(_ChatMessage.system(
            'This conversation is empty. Ask a question to begin!',
          ));
        } else {
          for (final m in detail.messages) {
            if (m.role == 'user') {
              _messages.add(_ChatMessage.user(m.content));
            } else {
              _messages.add(_ChatMessage.assistant(QueryResult(
                answer: m.content,
                riskScore: m.riskScore ?? 0,
                faithfulnessScore: m.faithfulnessScore ?? 0.0,
                sourceChunks: m.sourceChunks,
                wasBlocked: m.riskScore != null && m.riskScore! > 70,
              )));
            }
          }
        }
        _loading = false;
      });
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load session: ${friendlyErrorMessage(e)}'), backgroundColor: DS.roseSolid),
      );
    }
  }

  Future<void> _renameSession(ChatSessionSummary session) async {
    final titleCtrl = TextEditingController(text: session.title);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: DS.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DS.r16),
          side: const BorderSide(color: DS.border),
        ),
        title: Text('Rename Conversation', style: DS.sans(fontWeight: FontWeight.w700, color: Colors.white, fontSize: 16)),
        content: TextField(
          controller: titleCtrl,
          autofocus: true,
          style: DS.sans(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Enter conversation title...',
            hintStyle: DS.sans(color: DS.textSecondary),
            filled: true,
            fillColor: DS.surface,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(DS.r8), borderSide: const BorderSide(color: DS.border)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: DS.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: DS.primarySolid),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true && titleCtrl.text.trim().isNotEmpty) {
      final newTitle = titleCtrl.text.trim();
      try {
        await ApiService.renameChatSession(session.sessionId, newTitle);
        if (_activeSessionId == session.sessionId) {
          setState(() => _activeSessionTitle = newTitle);
        }
        await _loadSessions(keepActive: true);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Rename failed: ${friendlyErrorMessage(e)}'), backgroundColor: DS.roseSolid));
        }
      }
    }
  }

  Future<void> _deleteSession(ChatSessionSummary session) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: DS.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DS.r16),
          side: const BorderSide(color: DS.border),
        ),
        title: Text('Delete Conversation?', style: DS.sans(fontWeight: FontWeight.w700, color: Colors.white, fontSize: 16)),
        content: Text('Are you sure you want to delete "${session.title}"? This cannot be undone.', style: DS.sans(color: DS.textSecondary, fontSize: 13)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: DS.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: DS.roseSolid),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await ApiService.deleteChatSession(session.sessionId);
        if (_activeSessionId == session.sessionId) {
          _startNewChat();
        }
        await _loadSessions(keepActive: true);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Delete failed: ${friendlyErrorMessage(e)}'), backgroundColor: DS.roseSolid));
        }
      }
    }
  }

  void _stopGeneration() {
    if (!_loading) return;
    _cancelledByUser = true;
    ApiService.cancelActiveStream();
    final msg = _activeStreamMsg;
    setState(() {
      if (msg != null) {
        msg.isStreaming = false;
        msg.text = msg.text.trim().isEmpty
            ? 'Generation stopped.'
            : '${msg.text.trimRight()}\n\n*[Stopped by user]*';
      }
      _activeStreamMsg = null;
      _loading = false;
    });
    _scrollToBottom();
  }

  Future<void> _submit({String? retryText}) async {
    final text = (retryText ?? _queryCtrl.text).trim();
    if (text.isEmpty || _loading) return;

    if (retryText == null) {
      _queryCtrl.clear();
    }
    final placeholder = _ChatMessage.streaming(
      initialText: '',
      partialResult: null,
    );
    setState(() {
      _loading = true;
      _cancelledByUser = false;
      _activeStreamMsg = placeholder;
      _messages.add(_ChatMessage.user(text));
      _messages.add(placeholder);
    });
    _scrollToBottom();

    _ChatMessage streamMsg = placeholder;
    List<SourceChunk> sourceChunks = [];
    int riskScore = 0;
    bool receivedAnyEvent = false;

    try {
      final stream = ApiService.askQuestionStream(
        text,
        sessionId: _activeSessionId,
        docId: _selectedDocId,
      );
      await for (final event in stream) {
        if (!mounted) return;
        receivedAnyEvent = true;
        final type = event['type'];
        if (type == 'sources') {
          riskScore = (event['risk_score'] as num? ?? 0).round();
          final rawSources = event['source_chunks'] as List<dynamic>? ?? [];
          sourceChunks = rawSources.map((c) => SourceChunk.fromDynamic(c)).toList();
          setState(() {
            streamMsg.result = QueryResult(
              answer: streamMsg.text,
              riskScore: riskScore,
              faithfulnessScore: 0.0,
              sourceChunks: sourceChunks,
              wasBlocked: false,
            );
          });
          _scrollToBottom();
        } else if (type == 'token') {
          final token = event['token'] ?? '';
          setState(() {
            streamMsg.text += token;
          });
          _scrollToBottom();
        } else if (type == 'done' || type == 'blocked' || type == 'not_found') {
          final answer = event['answer'] ?? (streamMsg.text.isNotEmpty ? streamMsg.text : '');
          final rawSources = event['source_chunks'] as List<dynamic>?;
          final finalSources = rawSources != null
              ? rawSources.map((c) => SourceChunk.fromDynamic(c)).toList()
              : sourceChunks;
          final finalResult = QueryResult(
            answer: answer,
            riskScore: (event['risk_score'] as num? ?? riskScore).round(),
            faithfulnessScore: (event['faithfulness_score'] as num? ?? 0).toDouble(),
            sourceChunks: finalSources,
            wasBlocked: event['was_blocked'] ?? false,
          );

          final returnedSessionId = event['session_id'] is num
              ? (event['session_id'] as num).toInt()
              : null;
          final returnedTitle = event['session_title'];

          setState(() {
            streamMsg.text = answer;
            streamMsg.result = finalResult;
            streamMsg.isStreaming = false;
            if (returnedSessionId != null) {
              _activeSessionId = returnedSessionId;
            }
            if (returnedTitle != null) {
              _activeSessionTitle = returnedTitle;
            }
            _loading = false;
          });
          _scrollToBottom();
          _loadSessions(keepActive: true);
        }
      }

      if (!receivedAnyEvent && !_cancelledByUser) {
        // Empty stream / premature close -> invoke fallback
        try {
          final fallbackResult = await ApiService.askQuestion(
            text,
            sessionId: _activeSessionId,
            docId: _selectedDocId,
          );
          if (!mounted) return;
          setState(() {
            streamMsg.text = fallbackResult.answer;
            streamMsg.result = fallbackResult;
            streamMsg.isStreaming = false;
          });
        } catch (fallbackError) {
          if (!mounted) return;
          setState(() {
            _messages.remove(streamMsg);
            _messages.add(_ChatMessage.error(
              friendlyErrorMessage(fallbackError),
              retryQuery: text,
            ));
          });
        }
      }
    } catch (e) {
      if (!receivedAnyEvent && !_cancelledByUser) {
        try {
          final fallbackResult = await ApiService.askQuestion(
            text,
            sessionId: _activeSessionId,
            docId: _selectedDocId,
          );
          if (!mounted) return;
          setState(() {
            streamMsg.text = fallbackResult.answer;
            streamMsg.result = fallbackResult;
            streamMsg.isStreaming = false;
          });
        } catch (fallbackError) {
          if (!mounted) return;
          setState(() {
            _messages.remove(streamMsg);
            _messages.add(_ChatMessage.error(
              friendlyErrorMessage(fallbackError),
              retryQuery: text,
            ));
          });
        }
      } else if (mounted) {
        setState(() {
          streamMsg.isStreaming = false;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _activeStreamMsg = null;
          _loading = false;
        });
        _scrollToBottom();
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final showTypingIndicator = _loading && (_messages.isEmpty || !_messages.last.isStreaming);
    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 700;

    return ColoredBox(
      color: DS.bg,
      child: Column(children: [
        // ── Top bar ──
        _buildTopBar(isMobile),

        // ── Main Content Area: Sessions Sidebar + Chat ──
        Expanded(
          child: isMobile
              ? (_sidebarOpen
                  ? _buildSessionsSidebar(isMobile: true)
                  : Column(
                      children: [
                        Expanded(
                          child: ListView.builder(
                            controller: _scrollCtrl,
                            padding: const EdgeInsets.symmetric(horizontal: DS.s12, vertical: DS.s12),
                            itemCount: _messages.length + (showTypingIndicator ? 1 : 0),
                            itemBuilder: (_, i) {
                              if (i == _messages.length) return _buildTypingIndicator();
                              return _buildMessage(_messages[i], i, isMobile: true);
                            },
                          ),
                        ),
                        _buildInputBar(),
                      ],
                    ))
              : Row(
                  children: [
                    if (_sidebarOpen) _buildSessionsSidebar(isMobile: false),
                    Expanded(
                      child: Column(
                        children: [
                          Expanded(
                            child: ListView.builder(
                              controller: _scrollCtrl,
                              padding: const EdgeInsets.symmetric(horizontal: DS.s24, vertical: DS.s16),
                              itemCount: _messages.length + (showTypingIndicator ? 1 : 0),
                              itemBuilder: (_, i) {
                                if (i == _messages.length) return _buildTypingIndicator();
                                return _buildMessage(_messages[i], i, isMobile: false);
                              },
                            ),
                          ),
                          _buildInputBar(),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ]),
    );
  }

  Widget _buildSessionsSidebar({bool isMobile = false}) {
    return Container(
      width: isMobile ? double.infinity : 270,
      decoration: BoxDecoration(
        color: DS.surface,
        border: isMobile ? null : const Border(right: BorderSide(color: DS.border)),
      ),
      child: Column(
        children: [
          if (isMobile)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
              child: Row(
                children: [
                  TextButton.icon(
                    onPressed: () => setState(() => _sidebarOpen = false),
                    icon: const Icon(Icons.arrow_back_rounded, size: 16, color: DS.cyan),
                    label: Text('Back to Chat', style: DS.sans(fontSize: 13, color: DS.cyan, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
          // New Chat Button
          Padding(
            padding: const EdgeInsets.all(14),
            child: InkWell(
              onTap: () {
                _startNewChat();
                if (isMobile) setState(() => _sidebarOpen = false);
              },
              borderRadius: BorderRadius.circular(DS.r10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  color: DS.primarySolid,
                  borderRadius: BorderRadius.circular(DS.r8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.add_rounded, color: Colors.white, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      'New Conversation',
                      style: DS.sans(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                Text(
                  'PAST SESSIONS',
                  style: DS.sans(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                    color: DS.textSecondary,
                  ),
                ),
                const Spacer(),
                if (_sessionsLoading)
                  const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation(DS.indigo)),
                  )
                else
                  Text(
                    '${_sessions.length}',
                    style: DS.mono(fontSize: 11, color: DS.textSecondary),
                  ),
              ],
            ),
          ),
          const Divider(color: DS.border, height: 12),

          // Sessions List
          Expanded(
            child: _sessions.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'No previous chats.\nStart typing to create one!',
                        textAlign: TextAlign.center,
                        style: DS.sans(fontSize: 12, color: DS.textSecondary, height: 1.5),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    itemCount: _sessions.length,
                    itemBuilder: (ctx, idx) {
                      final s = _sessions[idx];
                      final isActive = s.sessionId == _activeSessionId;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 4),
                        decoration: BoxDecoration(
                          color: isActive ? DS.indigo.withOpacity(0.14) : Colors.transparent,
                          borderRadius: BorderRadius.circular(DS.r8),
                          border: Border.all(
                            color: isActive ? DS.indigo.withOpacity(0.4) : Colors.transparent,
                          ),
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: ListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                            leading: Icon(
                              isActive ? Icons.chat_bubble_rounded : Icons.chat_bubble_outline_rounded,
                              size: 16,
                              color: isActive ? DS.indigo : DS.textSecondary,
                            ),
                            title: Text(
                              s.title,
                              style: DS.sans(
                                fontSize: 12,
                                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                                color: isActive ? Colors.white : DS.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              '${s.messageCount} msg${s.messageCount == 1 ? '' : 's'}',
                              style: DS.sans(fontSize: 10, color: DS.textSecondary),
                            ),
                            onTap: () {
                              _selectSession(s.sessionId);
                              if (isMobile) setState(() => _sidebarOpen = false);
                            },
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.edit_outlined, size: 18, color: DS.textSecondary),
                                  onPressed: () => _renameSession(s),
                                  tooltip: 'Rename conversation',
                                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                                  padding: const EdgeInsets.all(12),
                                  splashRadius: 24,
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, size: 18, color: DS.rose),
                                  onPressed: () => _deleteSession(s),
                                  tooltip: 'Delete conversation',
                                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                                  padding: const EdgeInsets.all(12),
                                  splashRadius: 24,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),

          // Context indicator badge
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: DS.card,
              border: Border(top: BorderSide(color: DS.border)),
            ),
            child: Row(
              children: [
                const Icon(Icons.memory_rounded, size: 14, color: DS.emerald),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Multi-Turn Context Active',
                    style: DS.sans(fontSize: 11, color: DS.emerald, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(bool isMobile) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : DS.s24, vertical: isMobile ? 10 : DS.s16),
      decoration: const BoxDecoration(
        color: DS.surface,
        border: Border(bottom: BorderSide(color: DS.border)),
      ),
      child: Row(children: [
        // Sidebar / Sessions Toggle Button
        IconButton(
          onPressed: () => setState(() => _sidebarOpen = !_sidebarOpen),
          tooltip: 'Toggle past sessions',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          padding: const EdgeInsets.all(10),
          splashRadius: 24,
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _sidebarOpen ? DS.indigo.withOpacity(0.18) : DS.card,
              borderRadius: BorderRadius.circular(DS.r8),
              border: Border.all(color: _sidebarOpen ? DS.indigo : DS.border),
            ),
            child: Icon(
              _sidebarOpen ? Icons.chat_bubble_rounded : Icons.history_rounded,
              color: _sidebarOpen ? DS.indigo : DS.textSecondary,
              size: 16,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: DS.primarySolid,
            borderRadius: BorderRadius.circular(DS.r8),
          ),
          child: const Icon(Icons.smart_toy_outlined, color: Colors.white, size: 16),
        ),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(
            children: [
              Text(
                'DocScope AI',
                style: isMobile
                    ? DS.sans(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white)
                    : DS.heading3,
              ),
              if (_activeSessionId != null && !isMobile) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: DS.indigo.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      _activeSessionTitle,
                      style: DS.sans(fontSize: 11, fontWeight: FontWeight.w600, color: DS.indigo),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ],
          ),
          Row(children: [
            Container(
              width: 6, height: 6,
              decoration: const BoxDecoration(
                color: DS.emerald, shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                ApiService.isCompanyAdmin
                    ? (isMobile ? 'Superuser (All Vaults)' : 'Active · Global Superuser Vault (All Departments)')
                    : (isMobile ? '${ApiService.department} Vault' : 'Active · ${ApiService.department} Knowledge Base'),
                style: DS.caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ]),
        ])),
        // Security badges (desktop only)
        if (!isMobile) ...[
          _topBarBadge(Icons.security_outlined, DS.indigo, 'Injection Guard'),
          const SizedBox(width: 8),
          _topBarBadge(Icons.fact_check_outlined, DS.emerald, 'Faithfulness Check'),
          const SizedBox(width: 8),
        ],
        IconButton(
          onPressed: () {
            _startNewChat();
            if (isMobile) setState(() => _sidebarOpen = false);
          },
          tooltip: 'New conversation',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          padding: const EdgeInsets.all(10),
          splashRadius: 24,
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: DS.card,
              borderRadius: BorderRadius.circular(DS.r8),
              border: Border.all(color: DS.border),
            ),
            child: const Icon(Icons.add_comment_outlined, size: 16, color: DS.textSecondary),
          ),
        ),
      ]),
    );
  }

  Widget _topBarBadge(IconData icon, Color color, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(DS.r8),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 4),
        Text(label, style: DS.sans(
          fontSize: 10, fontWeight: FontWeight.w500, color: color,
        )),
      ]),
    );
  }

  Widget _buildMessage(_ChatMessage msg, int index, {bool isMobile = false}) {
    final isUser = msg.role == _Role.user;
    final isSystem = msg.role == _Role.system;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOut,
      builder: (_, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 12 * (1 - v)), child: child),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: DS.s16),
        child: isSystem
            ? _buildSystemMessage(msg)
            : isUser
                ? _buildUserMessage(msg, isMobile: isMobile)
                : _buildAssistantMessage(msg),
      ),
    );
  }

  Widget _buildSystemMessage(_ChatMessage msg) {
    return Center(child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      constraints: const BoxConstraints(maxWidth: 600),
      decoration: BoxDecoration(
        color: DS.indigo.withOpacity(0.06),
        borderRadius: BorderRadius.circular(DS.r12),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.info_outline, color: DS.indigo, size: 14),
        const SizedBox(width: 8),
        Flexible(child: Text(
          msg.text.replaceAll('**', ''),
          style: DS.sans(fontSize: 12, color: DS.textSecondary, height: 1.5),
          textAlign: TextAlign.center,
        )),
      ]),
    ));
  }

  Widget _buildUserMessage(_ChatMessage msg, {bool isMobile = false}) {
    return Row(mainAxisAlignment: MainAxisAlignment.end, children: [
      SizedBox(width: isMobile ? 20 : 80),
      Flexible(
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: const BoxDecoration(
            color: DS.hover,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(DS.r16),
              topRight: Radius.circular(DS.r16),
              bottomLeft: Radius.circular(DS.r16),
              bottomRight: Radius.circular(DS.r16),
            ),
          ),
          child: Text(msg.text, style: DS.sans(
            fontSize: 15, color: DS.textPrimary, height: 1.55,
          )),
        ),
      ),
      const SizedBox(width: 8),
      Container(
        width: 32, height: 32,
        decoration: BoxDecoration(
          color: DS.primarySolid,
          borderRadius: BorderRadius.circular(DS.r8),
        ),
        child: Center(child: Text(
          (ApiService.username.isNotEmpty ? ApiService.username[0] : 'U').toUpperCase(),
          style: DS.sans(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white),
        )),
      ),
    ]);
  }

  Widget _buildAssistantMessage(_ChatMessage msg) {
    final result = msg.result;
    final isBlocked = result?.wasBlocked ?? false;
    final isError = msg.role == _Role.error;

    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: 32, height: 32,
        decoration: BoxDecoration(
          color: isBlocked || isError ? DS.rose : DS.primarySolid,
          borderRadius: BorderRadius.circular(DS.r8),
        ),
        child: const Icon(Icons.smart_toy_outlined, color: Colors.white, size: 16),
      ),
      const SizedBox(width: 10),
      Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Security scores
        if (result != null || msg.isStreaming) ...[
          Wrap(spacing: 6, runSpacing: 6, children: [
            if (result != null) RiskBadge(score: result.riskScore),
            if (msg.isStreaming)
              StatusChip(
                label: msg.text.isEmpty ? 'SEARCHING VAULTS...' : 'STREAMING',
                color: DS.cyan,
                icon: Icons.sync,
              )
            else if (result != null && !result.wasBlocked)
              ScoreBadge(score: result.faithfulnessScore, label: 'Faithfulness'),
            if (result != null && result.wasBlocked)
              StatusChip(label: 'BLOCKED', color: DS.rose, icon: Icons.block),
          ]),
          const SizedBox(height: 8),
        ],

        // Answer card
        SurfaceCard(
          showTopBorder: true,
          accentColor: isBlocked || isError ? DS.rose : DS.indigo,
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SelectableText(
              msg.isStreaming
                  ? (msg.text.isEmpty ? 'Searching document vaults and generating answer...' : '${msg.text} ▌')
                  : msg.text,
              style: DS.sans(
                fontSize: 14, height: 1.7,
                color: isBlocked || isError
                    ? DS.roseText
                    : (msg.text.isEmpty ? DS.textSecondary : DS.textPrimary),
                fontStyle: msg.text.isEmpty && msg.isStreaming ? FontStyle.italic : FontStyle.normal,
              ),
            ),

            if (isError && msg.retryQuery != null) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _loading ? null : () => _submit(retryText: msg.retryQuery),
                  icon: const Icon(Icons.refresh_rounded, size: 15, color: DS.textPrimary),
                  label: Text(
                    'Retry',
                    style: DS.sans(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: DS.textPrimary,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    backgroundColor: DS.rose.withOpacity(0.22),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(DS.r8),
                      side: BorderSide(color: DS.rose.withOpacity(0.5)),
                    ),
                  ),
                ),
              ),
            ],

            // Copy button
            if (!isBlocked && !isError) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: msg.text));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Copied to clipboard'),
                        duration: Duration(seconds: 1),
                        backgroundColor: DS.primarySolid,
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: DS.surface,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: DS.border),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.copy_outlined, size: 12, color: DS.textSecondary),
                      const SizedBox(width: 5),
                      Text('Copy', style: DS.sans(
                        fontSize: 11, color: DS.textSecondary,
                      )),
                    ]),
                  ),
                ),
              ),
            ],
          ]),
        ),

        // Source chunks (expandable)
        if (result != null && result.sourceChunks.isNotEmpty) ...[
          const SizedBox(height: 8),
          _SourceChunksExpander(chunks: result.sourceChunks),
        ],
      ])),
    ]);
  }

  Widget _buildTypingIndicator() {
    return Row(children: [
      Container(
        width: 32, height: 32,
        decoration: BoxDecoration(
          color: DS.primarySolid,
          borderRadius: BorderRadius.circular(DS.r8),
        ),
        child: const Icon(Icons.smart_toy_outlined, color: Colors.white, size: 16),
      ),
      const SizedBox(width: 10),
      SurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: AnimatedBuilder(
          animation: _pulseCtrl,
          builder: (_, __) => Row(mainAxisSize: MainAxisSize.min, children: [
            Text('Processing through 4 AI modules', style: DS.caption),
            const SizedBox(width: 8),
            ...List.generate(3, (i) {
              final offset = (i * 0.33);
              final opacity = (((_pulseCtrl.value + offset) % 1.0) > 0.5 ? 1.0 : 0.3);
              return Padding(
                padding: const EdgeInsets.only(right: 3),
                child: AnimatedOpacity(
                  opacity: opacity,
                  duration: const Duration(milliseconds: 200),
                  child: Container(
                    width: 6, height: 6,
                    decoration: const BoxDecoration(
                      color: DS.indigo, shape: BoxShape.circle,
                    ),
                  ),
                ),
              );
            }),
          ]),
        ),
      ),
    ]);
  }

  Widget _buildInputBar() {
    DocInfo? selectedDoc;
    if (_selectedDocId != null) {
      for (final d in _availableDocs) {
        if (d.docId == _selectedDocId) {
          selectedDoc = d;
          break;
        }
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: DS.s16, vertical: 12),
      decoration: const BoxDecoration(
        color: DS.surface,
        border: Border(top: BorderSide(color: DS.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Targeted Document Scope Selector Strip ──
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                const Icon(Icons.tune_rounded, size: 14, color: DS.textMuted),
                const SizedBox(width: 6),
                Text(
                  'Scope:',
                  style: DS.sans(fontSize: 11, fontWeight: FontWeight.w600, color: DS.textMuted),
                ),
                const SizedBox(width: 8),
                PopupMenuButton<int?>(
                  tooltip: 'Select document scope',
                  onSelected: (val) {
                    setState(() => _selectedDocId = val);
                  },
                  offset: const Offset(0, -140),
                  color: DS.card,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(DS.r12),
                    side: const BorderSide(color: DS.border),
                  ),
                  itemBuilder: (ctx) => [
                    PopupMenuItem<int?>(
                      value: null,
                      child: Row(children: [
                        Icon(
                          Icons.public_rounded,
                          size: 15,
                          color: _selectedDocId == null ? DS.indigo : DS.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            ApiService.isCompanyAdmin
                                ? 'All Knowledge Vaults (All Departments)'
                                : 'All ${ApiService.department} Documents',
                            style: DS.sans(
                              fontSize: 12,
                              fontWeight: _selectedDocId == null ? FontWeight.w700 : FontWeight.w400,
                              color: _selectedDocId == null ? Colors.white : DS.textSecondary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (_selectedDocId == null)
                          const Icon(Icons.check_rounded, size: 16, color: DS.indigo),
                      ]),
                    ),
                    if (_availableDocs.isNotEmpty) const PopupMenuDivider(),
                    ..._availableDocs.map((doc) => PopupMenuItem<int?>(
                      value: doc.docId,
                      child: Row(children: [
                        Icon(
                          Icons.description_outlined,
                          size: 15,
                          color: _selectedDocId == doc.docId ? DS.cyan : DS.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                doc.filename,
                                style: DS.sans(
                                  fontSize: 12,
                                  fontWeight: _selectedDocId == doc.docId ? FontWeight.w700 : FontWeight.w400,
                                  color: _selectedDocId == doc.docId ? Colors.white : DS.textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (doc.deptName != null)
                                Text(
                                  doc.deptName!,
                                  style: DS.sans(fontSize: 10, color: DS.textMuted),
                                ),
                            ],
                          ),
                        ),
                        if (_selectedDocId == doc.docId)
                          const Icon(Icons.check_rounded, size: 16, color: DS.cyan),
                      ]),
                    )),
                  ],
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: selectedDoc != null ? DS.cyan.withOpacity(0.12) : DS.card,
                      borderRadius: BorderRadius.circular(DS.r8),
                      border: Border.all(
                        color: selectedDoc != null ? DS.cyan.withOpacity(0.5) : DS.border,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          selectedDoc != null ? Icons.description_outlined : Icons.public_rounded,
                          size: 13,
                          color: selectedDoc != null ? DS.cyan : DS.indigo,
                        ),
                        const SizedBox(width: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 220),
                          child: Text(
                            selectedDoc != null
                                ? selectedDoc.filename
                                : (ApiService.isCompanyAdmin ? 'All Departments' : 'All ${ApiService.department} Docs'),
                            style: DS.sans(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: selectedDoc != null ? Colors.white : DS.textPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.arrow_drop_down_rounded, size: 16, color: DS.textMuted),
                      ],
                    ),
                  ),
                ),
                if (selectedDoc != null) ...[
                  const SizedBox(width: 6),
                  IconButton(
                    onPressed: () => setState(() => _selectedDocId = null),
                    tooltip: 'Clear document filter',
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    padding: const EdgeInsets.all(12),
                    icon: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: DS.rose.withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close_rounded, size: 14, color: DS.rose),
                    ),
                  ),
                ],
                const Spacer(),
                if (_docsLoading)
                  const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.5, color: DS.cyan)),
              ],
            ),
          ),
          // ── Search Input Row ──
          Row(children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: DS.card,
                  borderRadius: BorderRadius.circular(DS.r12),
                  border: Border.all(
                    color: selectedDoc != null ? DS.cyan.withOpacity(0.4) : DS.border,
                  ),
                ),
                child: Row(children: [
                  const SizedBox(width: 12),
                  Icon(
                    selectedDoc != null ? Icons.filter_alt_rounded : Icons.search_rounded,
                    color: selectedDoc != null ? DS.cyan : DS.textMuted,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _queryCtrl,
                      style: DS.body,
                      decoration: InputDecoration.collapsed(
                        hintText: selectedDoc != null
                            ? 'Ask about ${selectedDoc.filename}'
                            : (ApiService.isCompanyAdmin
                                ? 'Ask across all vaults'
                                : 'Ask your department'),
                        hintStyle: DS.sans(fontSize: 14, color: DS.textMuted),
                      ).copyWith(
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        filled: false,
                      ),
                      onSubmitted: (_) => _submit(),
                      maxLines: 1,
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Quick prompts
                  _quickPromptBtn(),
                  const SizedBox(width: 8),
                ]),
              ),
            ),
            const SizedBox(width: 10),
            Tooltip(
              message: _loading ? 'Stop generating' : 'Send',
              child: GestureDetector(
                onTap: _loading ? _stopGeneration : _submit,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 48, height: 48,
                  decoration: BoxDecoration(
                    color: _loading ? DS.roseSolid : DS.primarySolid,
                    borderRadius: BorderRadius.circular(DS.r8),
                  ),
                  child: Icon(
                    _loading ? Icons.stop_rounded : Icons.send_rounded,
                    color: Colors.white, size: 20,
                  ),
                ),
              ),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _quickPromptBtn() {
    final prompts = ApiService.isCompanyAdmin
        ? [
            'What is the leave policy?',
            'What is the professional development budget?',
            'How do I submit an expense report?',
            'What are the working hours?',
            'What is the password policy?',
          ]
        : [
            'What is the leave policy?',
            'How do I submit an expense report?',
            'What are the working hours?',
            'How do I request a transfer?',
          ];

    return PopupMenuButton<String>(
      tooltip: 'Quick prompts',
      color: DS.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DS.r12),
        side: const BorderSide(color: DS.border),
      ),
      icon: const Icon(Icons.bolt_outlined, size: 18, color: DS.textSecondary),
      onSelected: (p) {
        _queryCtrl.text = p;
        _submit();
      },
      itemBuilder: (_) => prompts.map((p) => PopupMenuItem(
        value: p, height: 40,
        child: Text(p, style: DS.sans(fontSize: 13, color: DS.textPrimary)),
      )).toList(),
    );
  }
}

// ─── Source chunks expander ───

class _SourceChunksExpander extends StatefulWidget {
  final List<SourceChunk> chunks;
  const _SourceChunksExpander({required this.chunks});

  @override
  State<_SourceChunksExpander> createState() => _SourceChunksExpanderState();
}

class _SourceChunksExpanderState extends State<_SourceChunksExpander>
    with SingleTickerProviderStateMixin {
  bool _expanded = false;
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 280));
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  void _toggle() {
    setState(() => _expanded = !_expanded);
    if (_expanded) {
      _ctrl.forward();
    } else {
      _ctrl.reverse();
    }
  }

  void _openDocumentViewer(SourceChunk chunk) {
    if (chunk.docId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Document citation details not available for this chunk.'),
          backgroundColor: DS.card,
        ),
      );
      return;
    }
    showDialog(
      context: context,
      builder: (_) => DocumentViewerDialog(
        docId: chunk.docId!,
        targetChunkIndex: chunk.chunkIndex,
        initialFilename: chunk.filename,
        initialDepartment: chunk.departmentName,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      InkWell(
        onTap: _toggle,
        borderRadius: BorderRadius.circular(DS.r8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: DS.cyan.withOpacity(0.06),
            borderRadius: BorderRadius.circular(DS.r8),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.source_outlined, size: 13, color: DS.cyan),
            const SizedBox(width: 6),
            Text(
              '${widget.chunks.length} verifiable source citation${widget.chunks.length == 1 ? '' : 's'}',
              style: DS.sans(fontSize: 12, color: DS.cyan, fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 6),
            AnimatedRotation(
              turns: _expanded ? 0.5 : 0,
              duration: const Duration(milliseconds: 250),
              child: const Icon(Icons.keyboard_arrow_down_rounded, size: 14, color: DS.cyan),
            ),
          ]),
        ),
      ),
      SizeTransition(
        sizeFactor: _anim,
        child: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            children: widget.chunks.asMap().entries.map((e) {
              final chunk = e.value;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: DS.surface,
                  borderRadius: BorderRadius.circular(DS.r8),
                  border: Border.all(color: DS.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: DS.primarySolid,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Chunk #${chunk.chunkIndex + 1}',
                            style: DS.sans(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        if (chunk.filename != null) ...[
                          const SizedBox(width: 8),
                          const Icon(Icons.description_outlined, size: 13, color: DS.textSecondary),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              chunk.filename!,
                              style: DS.sans(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        if (chunk.departmentName != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: DS.indigo.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              chunk.departmentName!,
                              style: DS.sans(fontSize: 10, color: DS.indigo),
                            ),
                          ),
                        ],
                        const Spacer(),
                        // View in Document Button
                        if (chunk.docId != null)
                          InkWell(
                            onTap: () => _openDocumentViewer(chunk),
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: DS.amber.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.open_in_new_rounded, size: 11, color: DS.amber),
                                  const SizedBox(width: 4),
                                  Text(
                                    'View in Document',
                                    style: DS.sans(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: DS.amber,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      chunk.text.length > 320 ? '${chunk.text.substring(0, 320)}…' : chunk.text,
                      style: DS.mono(
                        fontSize: 11,
                        color: DS.textSecondary,
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ),
    ]);
  }
}

// ─── Message model ───

enum _Role { user, assistant, system, error }

class _ChatMessage {
  final _Role role;
  String text;
  QueryResult? result;
  bool isStreaming;
  final String? retryQuery;

  _ChatMessage._({
    required this.role,
    required this.text,
    this.result,
    this.isStreaming = false,
    this.retryQuery,
  });

  factory _ChatMessage.user(String text) => _ChatMessage._(role: _Role.user, text: text);
  factory _ChatMessage.system(String text) => _ChatMessage._(role: _Role.system, text: text);
  factory _ChatMessage.error(String text, {String? retryQuery}) =>
      _ChatMessage._(role: _Role.error, text: text, retryQuery: retryQuery);
  factory _ChatMessage.assistant(QueryResult r) => _ChatMessage._(
    role: _Role.assistant,
    text: r.answer,
    result: r,
  );
  factory _ChatMessage.streaming({String initialText = '', QueryResult? partialResult}) => _ChatMessage._(
    role: _Role.assistant,
    text: initialText,
    result: partialResult,
    isStreaming: true,
  );
}
