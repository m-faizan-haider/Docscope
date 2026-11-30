import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/api_service.dart';
import '../models/models.dart';
import '../widgets/theme.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<QueryHistory> _history = [];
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
      _history = await ApiService.getQueryHistory();
    } catch (e) {
      _error = friendlyErrorMessage(e);
    }
    if (mounted) setState(() => _loading = false);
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
              title: 'Query History',
              subtitle: 'Your past queries and AI responses',
              action: RefreshIconButton(onTap: _load),
            ),
            SizedBox(height: isMobile ? DS.s16 : DS.s24),

            if (_loading)
              Expanded(child: Column(children: List.generate(5, (_) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: const ShimmerBox(height: 80),
              ))))
            else if (_error != null)
              Expanded(child: Center(child: ErrorRetryCard(message: _error!, onRetry: _load)))
            else if (_history.isEmpty)
              Expanded(child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: DS.indigo.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.history, size: 36, color: DS.indigo),
                ),
                const SizedBox(height: 16),
                Text('No queries yet', style: DS.heading3),
                const SizedBox(height: 6),
                Text('Start asking questions to see your history here', style: DS.caption),
              ])))
            else
              Expanded(
                child: ListView.builder(
                  itemCount: _history.length,
                  itemBuilder: (_, i) => _buildHistoryCard(_history[i]),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryCard(QueryHistory q) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 300),
      builder: (_, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 8 * (1 - v)), child: child),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: DS.s12),
        decoration: BoxDecoration(
          color: DS.card,
          borderRadius: BorderRadius.circular(DS.r16),
          border: Border.all(
            color: q.wasBlocked ? DS.rose.withOpacity(0.3) : DS.border,
          ),
        ),
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: DS.s16, vertical: DS.s8),
            childrenPadding: const EdgeInsets.fromLTRB(DS.s16, 0, DS.s16, DS.s16),
            leading: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: q.wasBlocked ? DS.rose : DS.primarySolid,
                borderRadius: BorderRadius.circular(DS.r8),
              ),
              child: Icon(
                q.wasBlocked ? Icons.gpp_bad_outlined : Icons.chat_bubble_outline_rounded,
                color: Colors.white, size: 16,
              ),
            ),
            title: Text(
              q.queryText,
              style: GoogleFonts.inter(fontSize: 13, color: DS.textPrimary, fontWeight: FontWeight.w500),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(spacing: 6, runSpacing: 4, children: [
                RiskBadge(score: q.riskScore),
                if (q.faithfulnessScore != null)
                  ScoreBadge(score: q.faithfulnessScore!, label: 'Faithfulness'),
                if (q.wasBlocked)
                  const StatusChip(label: 'BLOCKED', color: DS.rose, icon: Icons.block),
                if (q.isFlagged == true)
                  const StatusChip(label: 'FLAGGED', color: DS.amber, icon: Icons.flag_outlined),
              ]),
            ),
            children: [
              if (q.answer != null && q.answer!.isNotEmpty) ...[
                const Divider(color: DS.border),
                const SizedBox(height: 8),
                SurfaceCard(
                  padding: const EdgeInsets.all(DS.s12),
                  child: SelectableText(
                    q.answer!,
                    style: GoogleFonts.inter(fontSize: 13, color: DS.textSecondary, height: 1.6),
                  ),
                ),
              ],
              if (q.createdAt != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.access_time, size: 11, color: DS.textMuted),
                    const SizedBox(width: 4),
                    Text(q.createdAt!, style: GoogleFonts.inter(fontSize: 11, color: DS.textMuted)),
                  ]),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
