import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:file_picker/file_picker.dart';
import '../services/api_service.dart';
import '../models/models.dart';
import '../widgets/theme.dart';
import '../widgets/document_viewer_dialog.dart';

class AdminDocumentsScreen extends StatefulWidget {
  const AdminDocumentsScreen({super.key});

  @override
  State<AdminDocumentsScreen> createState() => _AdminDocumentsScreenState();
}

class _AdminDocumentsScreenState extends State<AdminDocumentsScreen> {
  List<DocInfo> _docs = [];
  List<Department> _departments = [];
  bool _loading = true;
  bool _uploading = false;
  bool _seeding = false;
  String? _uploadStatusText;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      _docs = await ApiService.getDocuments();
      _departments = await ApiService.getDepartments();
    } catch (e) {
      _error = friendlyErrorMessage(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _seedDemoVault() async {
    setState(() => _seeding = true);
    try {
      final res = await ApiService.seedDemoVault();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(res['message'] ?? 'Enterprise Demo Vault seeded!'),
          backgroundColor: DS.emerald,
          behavior: SnackBarBehavior.floating,
        ));
        _load();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Seeding failed: ${friendlyErrorMessage(e)}'),
          backgroundColor: DS.rose,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _seeding = false);
    }
  }

  Future<void> _upload() async {
    if (_departments.isEmpty) return;

    int selectedDept = _departments.first.deptId;

    final dept = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: DS.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DS.r16),
            side: const BorderSide(color: DS.border),
          ),
          title: Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: DS.emerald,
                borderRadius: BorderRadius.circular(DS.r8),
              ),
              child: const Icon(Icons.upload_file, color: Colors.white, size: 16),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text('Select Target Department', style: DS.heading3)),
          ]),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Select the department knowledge vault to ingest the files into. Multi-file upload is supported.',
                  style: DS.caption,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<int>(
                  initialValue: selectedDept,
                  style: DS.body,
                  decoration: const InputDecoration(labelText: 'Department Vault'),
                  dropdownColor: DS.surface,
                  items: _departments
                      .map((d) => DropdownMenuItem(value: d.deptId, child: Text(d.deptName)))
                      .toList(),
                  onChanged: (v) => setDialogState(() => selectedDept = v!),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: GoogleFonts.inter(color: DS.textSecondary)),
            ),
            GestureDetector(
              onTap: () => Navigator.pop(ctx, selectedDept),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  color: DS.primarySolid,
                  borderRadius: BorderRadius.circular(DS.r8),
                ),
                child: Text('Select Files', style: GoogleFonts.inter(
                  fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white,
                )),
              ),
            ),
          ],
        ),
      ),
    );

    if (dept == null) return;

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt', 'md', 'pdf', 'csv', 'png', 'jpg', 'jpeg'],
      allowMultiple: true,
      withData: true,
    );

    if (result == null || result.files.isEmpty) return;

    final validFiles = result.files.where((f) => f.bytes != null).toList();
    if (validFiles.isEmpty) return;

    setState(() {
      _uploading = true;
      _uploadStatusText = 'Ingesting ${validFiles.length} file${validFiles.length == 1 ? '' : 's'}...';
    });

    try {
      if (validFiles.length == 1) {
        final single = validFiles.first;
        final accepted = await ApiService.uploadDocument(
          fileBytes: single.bytes!,
          fileName: single.name,
          deptId: dept,
        );

        final docId = accepted['doc_id'] as int?;
        final initialStatus = accepted['status'] as String? ?? 'processing';

        // Refresh documents list immediately so the new document appears in the table
        await _load();

        if (initialStatus == 'processing' && docId != null) {
          if (mounted) {
            setState(() => _uploadStatusText = 'Vectorizing ${single.name}...');
          }
          await _pollUntilReady(docId, single.name);
        } else {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('${single.name} uploaded and vectorized successfully'),
            backgroundColor: DS.emerald,
            behavior: SnackBarBehavior.floating,
          ));
        }
      } else {
        final uploadPayload = validFiles
            .map((f) => UploadFileInfo(bytes: f.bytes!, name: f.name))
            .toList();

        final res = await ApiService.uploadMultipleDocuments(
          files: uploadPayload,
          deptId: dept,
        );

        final docs = (res['documents'] as List?) ?? [];
        final failedCount = res['failed_count'] ?? 0;

        // Refresh table immediately so all queued documents appear with Processing status
        await _load();

        // Concurrently poll all processing docs in parallel
        final processingDocs = docs.where((d) => d['status'] == 'processing').toList();
        if (processingDocs.isNotEmpty && mounted) {
          setState(() => _uploadStatusText = 'Vectorizing ${processingDocs.length} file(s)...');
          await Future.wait(
            processingDocs.map((d) => _pollUntilReady(d['doc_id'] as int, d['filename'] as String)),
          );
        }

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
            '${docs.length} queued${failedCount > 0 ? ', $failedCount failed' : ''} — processing in background',
          ),
          backgroundColor: failedCount > 0 ? DS.amber : DS.emerald,
          behavior: SnackBarBehavior.floating,
        ));
      }
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Upload failed: ${friendlyErrorMessage(e)}'),
        backgroundColor: DS.rose,
      ));
    } finally {
      if (mounted) {
        setState(() {
          _uploading = false;
          _uploadStatusText = null;
        });
      }
    }
  }

  /// Polls GET /admin/upload/status/{docId} every 1.2s until status != 'processing'.
  /// In-place updates the document state in the table and shows a snackbar on completion or failure.
  Future<void> _pollUntilReady(int docId, String filename) async {
    const maxWait = Duration(minutes: 5);
    final deadline = DateTime.now().add(maxWait);

    while (DateTime.now().isBefore(deadline)) {
      await Future.delayed(const Duration(milliseconds: 1200));
      try {
        final status = await ApiService.getUploadStatus(docId);
        final s = status['status'] as String? ?? 'processing';
        if (s == 'ready' || s == 'failed') {
          final chunkCount = status['chunk_count'] as int? ?? 0;
          final err = status['error_message'] as String?;
          if (mounted) {
            setState(() {
              final idx = _docs.indexWhere((doc) => doc.docId == docId);
              if (idx != -1) {
                final old = _docs[idx];
                _docs[idx] = DocInfo(
                  docId: old.docId,
                  filename: old.filename,
                  deptId: old.deptId,
                  deptName: old.deptName,
                  chunkCount: chunkCount,
                  uploadedAt: old.uploadedAt,
                  status: s,
                  errorMessage: err,
                );
              }
            });
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(
                s == 'ready'
                    ? '$filename — vectorized ($chunkCount chunks)'
                    : '$filename failed: ${err ?? "Unknown error"}',
              ),
              backgroundColor: s == 'ready' ? DS.emerald : DS.rose,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 3),
            ));
          }
          return;
        }
        // Still processing — update status text
        if (mounted) {
          setState(() => _uploadStatusText = 'Vectorizing $filename...');
        }
      } catch (_) {
        // Network glitch — keep polling
      }
    }
    // Timeout
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('$filename processing timed out — check Documents list'),
        backgroundColor: DS.amber,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  Future<void> _deleteDocument(DocInfo d) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: DS.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DS.r16),
          side: const BorderSide(color: DS.border),
        ),
        title: Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: DS.rose,
              borderRadius: BorderRadius.circular(DS.r8),
            ),
            child: const Icon(Icons.delete_forever, color: Colors.white, size: 16),
          ),
          const SizedBox(width: 12),
          Text('Delete Document?', style: DS.heading3),
        ]),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Are you sure you want to delete "${d.filename}"?',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: DS.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'This will permanently remove the document from PostgreSQL and delete all its chunk vectors from ChromaDB.',
                style: DS.caption,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: GoogleFonts.inter(color: DS.textSecondary)),
          ),
          GestureDetector(
            onTap: () => Navigator.pop(ctx, true),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(
                color: DS.rose,
                borderRadius: BorderRadius.circular(DS.r8),
              ),
              child: Text(
                'Delete',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await ApiService.deleteDocument(d.docId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('"${d.filename}" deleted successfully'),
        backgroundColor: DS.emerald,
      ));
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Delete failed: ${friendlyErrorMessage(e)}'),
        backgroundColor: DS.rose,
      ));
    }
  }

  void _openDocViewer(DocInfo d) {
    showDialog(
      context: context,
      builder: (_) => DocumentViewerDialog(
        docId: d.docId,
        initialFilename: d.filename,
        initialDepartment: d.deptName,
      ),
    );
  }

  void _openExecutiveBriefing(DocInfo d) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.75),
      builder: (ctx) => _ExecutiveBriefingDialog(doc: d),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 600;
    return ColoredBox(
      color: DS.bg,
      child: Padding(
        padding: EdgeInsets.all(isMobile ? DS.s16 : DS.s24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              title: 'Documents',
              subtitle: 'Knowledge base — ${_docs.length} file${_docs.length == 1 ? '' : 's'} uploaded',
              action: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  RefreshIconButton(onTap: _load),
                  PrimaryButton(
                    label: _seeding ? 'Seeding...' : 'Seed Demo Vault',
                    icon: Icons.bolt,
                    loading: _seeding,
                    onTap: _seedDemoVault,
                  ),
                  PrimaryButton(
                    label: _uploading ? (_uploadStatusText ?? 'Uploading...') : 'Upload Documents',
                    icon: Icons.upload_file,
                    color: DS.emerald,
                    loading: _uploading,
                    onTap: _upload,
                  ),
                ],
              ),
            ),
            const SizedBox(height: DS.s24),

            if (_uploading || _docs.any((d) => d.status == 'processing')) ...[
              _buildLiveProcessingBanner(),
              const SizedBox(height: DS.s16),
            ],

            if (_loading)
              Expanded(child: Column(children: List.generate(5, (_) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: const ShimmerBox(height: 64),
              ))))
            else if (_error != null)
              Expanded(child: Center(child: ErrorRetryCard(message: _error!, onRetry: _load)))
            else if (_docs.isEmpty)
              Expanded(child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: const BoxDecoration(
                    color: DS.emerald,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.folder_open, color: Colors.white, size: 36),
                ),
                const SizedBox(height: 20),
                Text('No Documents Yet', style: DS.heading2),
                const SizedBox(height: 8),
                Text('Upload PDF, TXT, CSV, or Markdown files to build the knowledge base', style: DS.caption, textAlign: TextAlign.center),
                const SizedBox(height: 24),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    PrimaryButton(
                      label: 'Upload First Document',
                      icon: Icons.upload_file,
                      color: DS.emerald,
                      onTap: _upload,
                    ),
                    GestureDetector(
                      onTap: _seeding ? null : _seedDemoVault,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        decoration: BoxDecoration(
                          color: DS.primarySolid,
                          borderRadius: BorderRadius.circular(DS.r8),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          _seeding
                              ? const SizedBox(
                                  width: 16, height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.bolt, color: Colors.amberAccent, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            _seeding ? 'Seeding Demo Vault...' : 'Seed Boardroom Demo Vault',
                            style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white),
                          ),
                        ]),
                      ),
                    ),
                  ],
                ),
              ])))
            else
              Expanded(
                child: SurfaceCard(
                  padding: EdgeInsets.zero,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(DS.r12),
                    child: ListView.separated(
                      itemCount: _docs.length,
                      separatorBuilder: (_, __) => const Divider(color: DS.border, height: 1),
                      itemBuilder: (_, i) => _buildDocRow(_docs[i]),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDocRow(DocInfo d) {
    final ext = d.filename.contains('.') ? d.filename.split('.').last.toUpperCase() : 'DOC';
    final extColor = ext == 'PDF' ? DS.rose : ext == 'CSV' ? DS.emerald : ext == 'MD' ? DS.violet : DS.cyan;
    final isMobile = MediaQuery.of(context).size.width < 650;

    final st = d.status;
    final isReady = st == 'ready';
    final isFailed = st == 'failed';
    final badgeColor = isReady ? DS.emerald : isFailed ? DS.rose : DS.amber;
    final badgeLabel = isReady ? 'Ready' : isFailed ? 'Failed' : 'Processing';
    final badgeIcon = isReady ? Icons.check_circle_outline : isFailed ? Icons.error_outline : Icons.sync;

    if (isMobile) {
      return Material(
        color: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: extColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(DS.r8),
                      border: Border.all(color: extColor.withOpacity(0.25)),
                    ),
                    child: Icon(Icons.description_outlined, color: extColor, size: 16),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      d.filename,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: DS.textPrimary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  StatusChip(label: ext, color: extColor),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Dept: ${d.deptName ?? d.deptId}', style: GoogleFonts.inter(fontSize: 11, color: DS.textSecondary)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: badgeColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: badgeColor.withOpacity(0.4)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(badgeIcon, size: 11, color: badgeColor),
                        const SizedBox(width: 4),
                        Text(badgeLabel, style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600, color: badgeColor)),
                      ],
                    ),
                  ),
                  if (d.chunkCount > 0)
                    Text('${d.chunkCount} chunks', style: GoogleFonts.inter(fontSize: 11, color: DS.textMuted)),
                  Text(_formatDate(d.uploadedAt), style: GoogleFonts.inter(fontSize: 10, color: DS.textMuted)),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _openExecutiveBriefing(d),
                      icon: const Icon(Icons.bolt_rounded, size: 14, color: DS.emerald),
                      label: Text('AI Brief', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: DS.emerald)),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: DS.emerald.withOpacity(0.4)),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: () => _openDocViewer(d),
                    icon: const Icon(Icons.visibility_outlined, size: 18, color: DS.indigo),
                    tooltip: 'View Document',
                    style: IconButton.styleFrom(
                      backgroundColor: DS.indigo.withOpacity(0.1),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    onPressed: () => _deleteDocument(d),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18, color: DS.rose),
                    tooltip: 'Delete Document',
                    style: IconButton.styleFrom(
                      backgroundColor: DS.rose.withOpacity(0.1),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openDocViewer(d),
        borderRadius: BorderRadius.circular(DS.r8),
        hoverColor: DS.indigo.withOpacity(0.04),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: DS.s16, vertical: DS.s12),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: extColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(DS.r8),
                border: Border.all(color: extColor.withOpacity(0.25)),
              ),
              child: Icon(Icons.description_outlined, color: extColor, size: 18),
            ),
            const SizedBox(width: DS.s12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.filename, style: GoogleFonts.inter(
                fontSize: 13, fontWeight: FontWeight.w500, color: DS.textPrimary,
              ), overflow: TextOverflow.ellipsis),
              const SizedBox(height: 3),
              Row(children: [
                StatusChip(label: ext, color: extColor),
                const SizedBox(width: 8),
                Text('Dept: ${d.deptName ?? d.deptId}', style: GoogleFonts.inter(
                  fontSize: 11, color: DS.textSecondary,
                )),
                const SizedBox(width: 8),
                // ── Async processing status badge ──
                Builder(builder: (_) {
                  final st = d.status;
                  final isReady = st == 'ready';
                  final isFailed = st == 'failed';
                  final badgeColor = isReady ? DS.emerald : isFailed ? DS.rose : DS.amber;
                  final badgeLabel = isReady ? 'Ready' : isFailed ? 'Failed' : 'Processing';
                  final badgeIcon = isReady ? Icons.check_circle_outline : isFailed ? Icons.error_outline : Icons.sync;
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: badgeColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: badgeColor.withOpacity(0.4)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(badgeIcon, size: 11, color: badgeColor),
                        const SizedBox(width: 4),
                        Text(badgeLabel, style: GoogleFonts.inter(
                          fontSize: 10, fontWeight: FontWeight.w600, color: badgeColor,
                        )),
                      ],
                    ),
                  );
                }),
              ]),
              // ── Chunk count + error info ──
              if (d.chunkCount > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text('${d.chunkCount} chunks', style: GoogleFonts.inter(
                    fontSize: 10, color: DS.textMuted,
                  )),
                ),
              if (d.errorMessage != null && d.errorMessage!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text('Error: ${d.errorMessage}', style: GoogleFonts.inter(
                    fontSize: 10, color: DS.rose,
                  ), overflow: TextOverflow.ellipsis),
                ),
            ])),
            const SizedBox(width: DS.s8),
            Text(
              _formatDate(d.uploadedAt),
              style: GoogleFonts.inter(fontSize: 10, color: DS.textMuted),
              textAlign: TextAlign.right,
            ),
            const SizedBox(width: DS.s12),
            // 1-Click AI Briefing & Risk Radar button
            Tooltip(
              message: '1-Click AI Executive Briefing & Risk Radar',
              child: InkWell(
                onTap: () => _openExecutiveBriefing(d),
                borderRadius: BorderRadius.circular(DS.r8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: DS.emerald.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(DS.r8),
                    border: Border.all(color: DS.emerald.withOpacity(0.35)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.bolt_rounded, size: 14, color: DS.emerald),
                      const SizedBox(width: 4),
                      Text(
                        'AI Brief',
                        style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: DS.emerald),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: DS.s8),
            // View document button
            Tooltip(
              message: 'View chunks & text',
              child: InkWell(
                onTap: () => _openDocViewer(d),
                borderRadius: BorderRadius.circular(DS.r8),
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: DS.indigo.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(DS.r8),
                    border: Border.all(color: DS.indigo.withOpacity(0.25)),
                  ),
                  child: const Icon(
                    Icons.visibility_outlined,
                    size: 16,
                    color: DS.indigo,
                  ),
                ),
              ),
            ),
            const SizedBox(width: DS.s8),
            // Document deletion button
            Tooltip(
              message: 'Delete document',
              child: InkWell(
                onTap: () => _deleteDocument(d),
                borderRadius: BorderRadius.circular(DS.r8),
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: DS.rose.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(DS.r8),
                    border: Border.all(color: DS.rose.withOpacity(0.2)),
                  ),
                  child: const Icon(
                    Icons.delete_outline_rounded,
                    size: 16,
                    color: DS.rose,
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _buildLiveProcessingBanner() {
    final processingCount = _docs.where((d) => d.status == 'processing').length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: DS.indigo.withOpacity(0.08),
        borderRadius: BorderRadius.circular(DS.r12),
        border: Border.all(color: DS.indigo.withOpacity(0.35)),
        boxShadow: DS.cardElevation,
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              valueColor: AlwaysStoppedAnimation<Color>(DS.indigo),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Asynchronous Ingestion Pipeline Active',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: DS.indigo.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: DS.indigo.withOpacity(0.4)),
                      ),
                      child: Text(
                        'Celery + ChromaDB',
                        style: GoogleFonts.jetBrainsMono(
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                          color: DS.cyan,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  _uploadStatusText ??
                      (processingCount > 0
                          ? '$processingCount document(s) currently being parsed, chunked, and vectorized.'
                          : 'Processing upload in background...'),
                  style: GoogleFonts.inter(fontSize: 11, color: DS.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(String? raw) {
    if (raw == null) return '';
    try {
      final dt = DateTime.parse(raw).toLocal();
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) {
      return raw.length > 10 ? raw.substring(0, 10) : raw;
    }
  }
}

class _ExecutiveBriefingDialog extends StatefulWidget {
  final DocInfo doc;
  const _ExecutiveBriefingDialog({required this.doc});

  @override
  State<_ExecutiveBriefingDialog> createState() => _ExecutiveBriefingDialogState();
}

class _ExecutiveBriefingDialogState extends State<_ExecutiveBriefingDialog> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _briefing;

  @override
  void initState() {
    super.initState();
    _loadBriefing();
  }

  Future<void> _loadBriefing() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiService.summarizeDocument(widget.doc.docId);
      if (mounted) setState(() => _briefing = res);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final riskRadar = _briefing?['risk_radar'] as Map<String, dynamic>?;
    final confLevel = riskRadar?['confidentiality_level'] ?? 'CONFIDENTIAL';
    final riskScore = riskRadar?['risk_score'] ?? 45;
    final entities = (riskRadar?['detected_entities'] as List?)?.map((e) => e.toString()).toList() ?? [];
    final summaryText = _briefing?['summary'] ?? '';

    Color confColor = DS.emerald;
    if (confLevel == 'RESTRICTED') {
      confColor = DS.rose;
    } else if (confLevel == 'CONFIDENTIAL') {
      confColor = DS.amber;
    }

    return AlertDialog(
      backgroundColor: DS.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: DS.indigo.withOpacity(0.4)),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: DS.primarySolid,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.bolt_rounded, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AI Executive Briefing & Risk Radar',
                  style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, color: DS.textPrimary),
                ),
                Text(
                  '${widget.doc.filename} • ${widget.doc.deptName}',
                  style: GoogleFonts.inter(fontSize: 11, color: DS.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: _loading
            ? const SizedBox(
                height: 220,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: DS.indigo),
                      SizedBox(height: 16),
                      Text('Running Sentinel Risk Radar & AI summarization...', style: TextStyle(color: DS.textSecondary, fontSize: 12)),
                    ],
                  ),
                ),
              )
            : _error != null
                ? SizedBox(
                    height: 180,
                    child: Center(
                      child: Text('Failed to generate briefing: $_error', style: const TextStyle(color: DS.rose)),
                    ),
                  )
                : SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Risk Radar Header
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: DS.bg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: confColor.withOpacity(0.4)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.radar_rounded, size: 16, color: confColor),
                                  const SizedBox(width: 6),
                                  Text(
                                    'SENTINEL RISK RADAR',
                                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: confColor),
                                  ),
                                  const Spacer(),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: confColor.withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      '$confLevel ($riskScore/100)',
                                      style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w700, color: confColor),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: entities.map((e) => Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: DS.surface,
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: DS.border),
                                  ),
                                  child: Text(
                                    e,
                                    style: GoogleFonts.inter(fontSize: 11, color: DS.textSecondary),
                                  ),
                                )).toList(),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Executive Summary Box
                        Text(
                          'Executive Takeaways',
                          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: DS.textPrimary),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: DS.bg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: DS.border),
                          ),
                          child: SelectableText(
                            summaryText,
                            style: GoogleFonts.inter(fontSize: 13, height: 1.5, color: DS.textPrimary),
                          ),
                        ),
                      ],
                    ),
                  ),
      ),
      actions: [
        if (_briefing != null)
          TextButton.icon(
            icon: const Icon(Icons.copy_rounded, size: 15, color: DS.cyan),
            label: Text('Copy Briefing', style: GoogleFonts.inter(color: DS.cyan, fontWeight: FontWeight.w600)),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: summaryText));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Executive briefing copied to clipboard!'), backgroundColor: DS.emerald),
              );
            },
          ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: DS.indigo),
          onPressed: () => Navigator.pop(context),
          child: Text('Done', style: GoogleFonts.inter(fontWeight: FontWeight.w700, color: Colors.white)),
        ),
      ],
    );
  }
}
