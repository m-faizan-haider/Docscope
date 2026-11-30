import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import 'theme.dart';

class DocumentViewerDialog extends StatefulWidget {
  final int docId;
  final int? targetChunkIndex;
  final String? initialFilename;
  final String? initialDepartment;

  const DocumentViewerDialog({
    super.key,
    required this.docId,
    this.targetChunkIndex,
    this.initialFilename,
    this.initialDepartment,
  });

  @override
  State<DocumentViewerDialog> createState() => _DocumentViewerDialogState();
}

class _DocumentViewerDialogState extends State<DocumentViewerDialog>
    with SingleTickerProviderStateMixin {
  bool _loading = true;
  String? _error;
  DocumentViewData? _data;
  late TabController _tabController;
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  String _searchFilter = '';
  bool _summarizing = false;
  String? _summaryText;
  String? _summaryError;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadDocument();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _generateSummary() async {
    setState(() {
      _summarizing = true;
      _summaryError = null;
    });
    try {
      final res = await ApiService.summarizeDocument(widget.docId);
      if (!mounted) return;
      setState(() {
        _summaryText = res['summary'] as String? ?? 'No summary generated.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _summaryError = friendlyErrorMessage(e);
      });
    } finally {
      if (mounted) setState(() => _summarizing = false);
    }
  }

  Future<void> _loadDocument() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final docData = await ApiService.getDocumentView(widget.docId);
      if (!mounted) return;
      setState(() {
        _data = docData;
        _loading = false;
      });

      // Auto-scroll to target chunk if specified
      if (widget.targetChunkIndex != null && docData.chunks.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _scrollToTargetChunk(docData.chunks);
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(e);
        _loading = false;
      });
    }
  }

  void _scrollToTargetChunk(List<SourceChunk> chunks) {
    if (!_scrollController.hasClients) return;
    final targetIdx = chunks.indexWhere((c) => c.chunkIndex == widget.targetChunkIndex);
    if (targetIdx != -1) {
      // Estimated height per card ~160px
      final targetOffset = (targetIdx * 170.0).clamp(
        0.0,
        _scrollController.position.maxScrollExtent,
      );
      _scrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final dialogWidth = size.width > 900 ? 860.0 : size.width * 0.94;
    final dialogHeight = size.height > 850 ? 760.0 : size.height * 0.88;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: dialogWidth,
          height: dialogHeight,
          decoration: BoxDecoration(
            color: DS.surface,
            borderRadius: BorderRadius.circular(DS.r16),
            border: Border.all(color: DS.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.5),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            children: [
              _buildHeader(),
              _buildControlBar(),
              Expanded(
                child: _loading
                    ? _buildLoading()
                    : _error != null
                        ? _buildError()
                        : _buildContent(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final filename = _data?.filename ?? widget.initialFilename ?? 'Document Viewer';
    final deptName = _data?.departmentName ?? widget.initialDepartment ?? 'Department Vault';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: const BoxDecoration(
        color: DS.card,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(DS.r16),
          topRight: Radius.circular(DS.r16),
        ),
        border: Border(bottom: BorderSide(color: DS.border)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: DS.primarySolid,
              borderRadius: BorderRadius.circular(DS.r8),
            ),
            child: const Icon(Icons.description_outlined, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        filename,
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: DS.indigo.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: DS.indigo.withOpacity(0.35)),
                      ),
                      child: Text(
                        'ID: ${widget.docId}',
                        style: GoogleFonts.jetBrainsMono(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: DS.indigo,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Icon(Icons.corporate_fare, size: 12, color: DS.textSecondary),
                    const SizedBox(width: 4),
                    Text(
                      deptName,
                      style: GoogleFonts.inter(fontSize: 12, color: DS.textSecondary),
                    ),
                    if (_data != null) ...[
                      const SizedBox(width: 10),
                      Text('•', style: TextStyle(color: DS.textSecondary)),
                      const SizedBox(width: 10),
                      Text(
                        '${_data!.chunkCount} total chunks',
                        style: GoogleFonts.inter(fontSize: 12, color: DS.cyan),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, color: DS.textSecondary, size: 22),
            tooltip: 'Close Viewer',
          ),
        ],
      ),
    );
  }

  Widget _buildControlBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: const BoxDecoration(
        color: DS.surface,
        border: Border(bottom: BorderSide(color: DS.border)),
      ),
      child: Row(
        children: [
          // View Mode TabBar
          Container(
            height: 36,
            decoration: BoxDecoration(
              color: DS.card,
              borderRadius: BorderRadius.circular(DS.r8),
              border: Border.all(color: DS.border),
            ),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              indicator: BoxDecoration(
                color: DS.primarySolid,
                borderRadius: BorderRadius.circular(6),
              ),
              labelColor: Colors.white,
              unselectedLabelColor: DS.textSecondary,
              labelStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600),
              tabs: const [
                Tab(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.view_agenda_outlined, size: 14),
                      SizedBox(width: 6),
                      Text('Chunk Explorer'),
                    ],
                  ),
                ),
                Tab(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.auto_stories_outlined, size: 14),
                      SizedBox(width: 6),
                      Text('Continuous Reader'),
                    ],
                  ),
                ),
                Tab(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.auto_awesome, size: 14),
                      SizedBox(width: 6),
                      Text('AI Summary'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          // Search filter inside document
          Expanded(
            child: SizedBox(
              height: 36,
              child: TextField(
                controller: _searchCtrl,
                style: GoogleFonts.inter(fontSize: 12, color: Colors.white),
                onChanged: (val) {
                  setState(() {
                    _searchFilter = val.trim().toLowerCase();
                  });
                },
                decoration: InputDecoration(
                  hintText: 'Search within document...',
                  hintStyle: GoogleFonts.inter(fontSize: 12, color: DS.textSecondary),
                  prefixIcon: const Icon(Icons.search, size: 16, color: DS.textSecondary),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 14, color: DS.textSecondary),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _searchFilter = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: DS.card,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(DS.r8),
                    borderSide: const BorderSide(color: DS.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(DS.r8),
                    borderSide: const BorderSide(color: DS.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(DS.r8),
                    borderSide: const BorderSide(color: DS.indigo),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Copy All button
          if (_data != null)
            IconButton(
              icon: const Icon(Icons.copy_outlined, size: 18, color: DS.textSecondary),
              tooltip: 'Copy Full Document Text',
              onPressed: () {
                Clipboard.setData(ClipboardData(text: _data!.fullText));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Document full text copied to clipboard'),
                    backgroundColor: DS.indigo,
                    duration: Duration(seconds: 2),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildLoading() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 38,
            height: 38,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              valueColor: AlwaysStoppedAnimation<Color>(DS.indigo),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Reconstructing document chunks from vector store...',
            style: GoogleFonts.inter(fontSize: 13, color: DS.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, color: DS.rose, size: 48),
            const SizedBox(height: 12),
            Text(
              'Failed to load document',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _error ?? 'An unknown error occurred.',
              style: GoogleFonts.inter(fontSize: 13, color: DS.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _loadDocument,
              style: ElevatedButton.styleFrom(
                backgroundColor: DS.indigo,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(DS.r8)),
              ),
              icon: const Icon(Icons.refresh, size: 16, color: Colors.white),
              label: const Text('Try Again', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_data == null) return const SizedBox.shrink();

    return TabBarView(
      controller: _tabController,
      children: [
        _buildChunkExplorerTab(),
        _buildContinuousReaderTab(),
        _buildSummaryTab(),
      ],
    );
  }

  Widget _buildChunkExplorerTab() {
    final allChunks = _data!.chunks;
    final filtered = _searchFilter.isEmpty
        ? allChunks
        : allChunks.where((c) => c.text.toLowerCase().contains(_searchFilter)).toList();

    if (filtered.isEmpty) {
      return Center(
        child: Text(
          'No chunks match "$_searchFilter"',
          style: GoogleFonts.inter(fontSize: 14, color: DS.textSecondary),
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(20),
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final chunk = filtered[index];
        final isTarget = widget.targetChunkIndex != null &&
            chunk.chunkIndex == widget.targetChunkIndex;

        return _buildChunkCard(chunk, isTarget);
      },
    );
  }

  Widget _buildChunkCard(SourceChunk chunk, bool isTarget) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: isTarget ? DS.amber.withOpacity(0.08) : DS.card,
        borderRadius: BorderRadius.circular(DS.r12),
        border: Border.all(
          color: isTarget ? DS.amber : DS.border,
          width: isTarget ? 1.8 : 1.0,
        ),
        boxShadow: isTarget ? DS.cardElevation : null,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // Chunk Index Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isTarget ? DS.amber : DS.primarySolid,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Chunk #${chunk.chunkIndex + 1}',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                if (isTarget) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: DS.amber.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: DS.amber.withOpacity(0.6)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.star_rounded, size: 13, color: DS.amber),
                        const SizedBox(width: 4),
                        Text(
                          'CITED EVIDENCE IN QUERY ANSWER',
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: DS.amber,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const Spacer(),
                Text(
                  '${chunk.text.split(RegExp(r'\s+')).length} words',
                  style: GoogleFonts.jetBrainsMono(fontSize: 11, color: DS.textSecondary),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: chunk.text));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Chunk #${chunk.chunkIndex + 1} copied'),
                        backgroundColor: DS.indigo,
                        duration: const Duration(seconds: 1),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(4),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: const Icon(Icons.copy_outlined, size: 14, color: DS.textSecondary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SelectableText(
              chunk.text,
              style: GoogleFonts.jetBrainsMono(
                fontSize: 13,
                height: 1.6,
                color: isTarget ? Colors.white : DS.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContinuousReaderTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: DS.card,
          borderRadius: BorderRadius.circular(DS.r12),
          border: Border.all(color: DS.border),
        ),
        child: SelectableText(
          _data!.fullText.isEmpty
              ? 'No textual content available in this document.'
              : _data!.fullText,
          style: GoogleFonts.inter(
            fontSize: 14,
            height: 1.8,
            color: DS.textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryTab() {
    if (_summarizing) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 38,
              height: 38,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                valueColor: AlwaysStoppedAnimation<Color>(DS.violet),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'DocScope Local LLM is synthesizing document key takeaways...',
              style: GoogleFonts.inter(fontSize: 13, color: DS.textSecondary),
            ),
          ],
        ),
      );
    }

    if (_summaryError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, color: DS.rose, size: 36),
            const SizedBox(height: 10),
            Text('Summary generation failed', style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white)),
            const SizedBox(height: 4),
            Text(_summaryError!, style: DS.caption),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: DS.indigo),
              onPressed: _generateSummary,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Try Again'),
            ),
          ],
        ),
      );
    }

    if (_summaryText == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: DS.violet.withOpacity(0.12),
                shape: BoxShape.circle,
                border: Border.all(color: DS.violet.withOpacity(0.3)),
              ),
              child: const Icon(Icons.auto_awesome, color: DS.violet, size: 38),
            ),
            const SizedBox(height: 18),
            Text(
              'Instant AI Executive Summary',
              style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w700, color: Colors.white),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                'Synthesize high-level key takeaways, topics, and classification from vectorized chunks using on-premise Ollama.',
                style: GoogleFonts.inter(fontSize: 12, color: DS.textSecondary),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 22),
            GestureDetector(
              onTap: _generateSummary,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  color: DS.primarySolid,
                  borderRadius: BorderRadius.circular(DS.r8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.bolt_rounded, color: Colors.white, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      'Generate Executive Summary',
                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: DS.violet.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: DS.violet.withOpacity(0.4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.verified_rounded, size: 14, color: DS.violet),
                    const SizedBox(width: 6),
                    Text(
                      'AI EXECUTIVE BRIEFING',
                      style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w800, color: DS.violet),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.refresh_rounded, size: 18, color: DS.textSecondary),
                tooltip: 'Regenerate Summary',
                onPressed: _generateSummary,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: DS.card,
              borderRadius: BorderRadius.circular(DS.r12),
              border: Border.all(color: DS.violet.withOpacity(0.3)),
              boxShadow: DS.cardElevation,
            ),
            child: SelectableText(
              _summaryText!,
              style: GoogleFonts.inter(
                fontSize: 14,
                height: 1.7,
                color: DS.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
