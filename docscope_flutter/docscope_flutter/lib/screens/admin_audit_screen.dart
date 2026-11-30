import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../models/models.dart';
import '../widgets/theme.dart';

// AuditLog model updated to match backend AuditLogOut schema:
// { query_id, username, query_text, risk_score, was_blocked,
//   response_text?, faithfulness_score?, timestamp }

class AdminAuditScreen extends StatefulWidget {
  const AdminAuditScreen({super.key});

  @override
  State<AdminAuditScreen> createState() => _AdminAuditScreenState();
}

class _AdminAuditScreenState extends State<AdminAuditScreen> {
  List<AuditLog> _logs = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      _logs = await ApiService.getAuditLogs();
    } catch (e) {
      _error = friendlyErrorMessage(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _exportCsv() async {
    final url = ApiService.getAuditLogsCsvUrl();
    final uri = Uri.parse(url);
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (mounted) {
        if (launched) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Exporting SOC-2 / ISO 27001 Audit Compliance CSV...'),
              backgroundColor: DS.emerald,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not trigger automatic download. Please verify popup permissions.'),
              backgroundColor: DS.rose,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('CSV export failed: ${friendlyErrorMessage(e)}'),
            backgroundColor: DS.rose,
          ),
        );
      }
    }
  }

  Future<void> _generatePdfReport() async {
    final url = ApiService.getAuditLogsReportUrl();
    final uri = Uri.parse(url);
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (mounted) {
        if (launched) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Opening Executive SOC-2 & ISO 27001 Security Audit Report (Print to PDF)...'),
              backgroundColor: DS.emerald,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not open report URL. Please check popup permissions.'),
              backgroundColor: DS.rose,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Report generation failed: ${friendlyErrorMessage(e)}'),
            backgroundColor: DS.rose,
          ),
        );
      }
    }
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
              title: 'Audit Logs',
              subtitle: 'Full query trail — all users, all departments',
              action: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  PrimaryButton(
                    label: 'Executive Audit Report',
                    icon: Icons.description_outlined,
                    onTap: _generatePdfReport,
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: DS.textPrimary,
                      backgroundColor: DS.card,
                      side: const BorderSide(color: DS.border),
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(DS.r8)),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                    icon: const Icon(Icons.file_download_outlined, size: 18, color: DS.textSecondary),
                    label: Text(
                      'Export CSV',
                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    onPressed: _exportCsv,
                  ),
                  RefreshIconButton(onTap: _load),
                ],
              ),
            ),
            const SizedBox(height: DS.s24),

            if (_loading)
              Expanded(child: Column(children: List.generate(6, (_) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: const ShimmerBox(height: 72),
              ))))
            else if (_error != null)
              Expanded(child: Center(child: ErrorRetryCard(message: _error!, onRetry: _load)))
            else if (_logs.isEmpty)
              Expanded(child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: DS.indigo.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.receipt_long_outlined, size: 36, color: DS.indigo),
                ),
                const SizedBox(height: 16),
                Text('No audit logs yet', style: DS.heading3),
                const SizedBox(height: 6),
                Text('Logs will appear here once users start querying', style: DS.caption),
              ])))
            else
              Expanded(
                child: SurfaceCard(
                  padding: EdgeInsets.zero,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(DS.r12),
                    child: ListView.separated(
                      itemCount: _logs.length,
                      separatorBuilder: (_, __) => const Divider(color: DS.border, height: 1),
                      itemBuilder: (_, i) => _buildLogRow(_logs[i]),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogRow(AuditLog log) {
    final isBlocked = log.wasBlocked;
    final riskScore = log.riskScore ?? 0.0;
    final faithfulness = log.faithfulnessScore;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: DS.s16, vertical: DS.s12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Icon
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: isBlocked ? DS.rose.withOpacity(0.1) : DS.indigo.withOpacity(0.1),
            borderRadius: BorderRadius.circular(DS.r8),
          ),
          child: Icon(
            isBlocked ? Icons.gpp_bad_outlined : Icons.receipt_long_outlined,
            color: isBlocked ? DS.rose : DS.indigo,
            size: 16,
          ),
        ),
        const SizedBox(width: DS.s12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Query text
          Text(
            log.queryText,
            style: GoogleFonts.inter(fontSize: 13, color: DS.textPrimary),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 4, children: [
            // Username
            if (log.username != null)
              StatusChip(label: log.username!, color: DS.indigo, icon: Icons.person_outline),
            // Risk score
            RiskBadge(score: riskScore.round()),
            // Faithfulness
            if (faithfulness != null)
              ScoreBadge(score: faithfulness, label: 'Faithful'),
            // Blocked
            if (isBlocked)
              const StatusChip(label: 'BLOCKED', color: DS.rose, icon: Icons.block),
          ]),
        ])),
        const SizedBox(width: DS.s8),
        // Timestamp
        Text(
          _formatDate(log.createdAt),
          style: GoogleFonts.inter(fontSize: 12, color: DS.textSecondary, height: 1.35),
          textAlign: TextAlign.right,
        ),
      ]),
    );
  }

  String _formatDate(String? raw) {
    if (raw == null) return '';
    try {
      final dt = DateTime.parse(raw).toLocal();
      return '${dt.day}/${dt.month}/${dt.year}\n${dt.hour.toString().padLeft(2,'0')}:${dt.minute.toString().padLeft(2,'0')}';
    } catch (_) {
      return raw.length > 16 ? raw.substring(0, 16) : raw;
    }
  }
}
