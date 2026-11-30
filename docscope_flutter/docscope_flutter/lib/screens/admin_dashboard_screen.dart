import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../services/api_service.dart';
import '../models/models.dart';
import '../widgets/theme.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen>
    with TickerProviderStateMixin {
  DashboardStats? _stats;
  bool _loading = true;
  String? _error;
  int? _licenseDaysRemaining;
  String? _licenseTier;

  late AnimationController _staggerCtrl;

  @override
  void initState() {
    super.initState();
    _staggerCtrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 800),
    );
    _load();
  }

  @override
  void dispose() { _staggerCtrl.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      _stats = await ApiService.getDashboardStats();
      try {
        final lic = await ApiService.getLicenseStatus();
        _licenseDaysRemaining = lic['days_remaining'] as int?;
        _licenseTier = lic['tier'] as String?;
      } catch (_) {}
      _staggerCtrl.forward(from: 0);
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
      child: SingleChildScrollView(
        padding: EdgeInsets.all(isMobile ? DS.s16 : DS.s24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // ── Header ──
          SectionHeader(
            title: _stats?.companyName != null && _stats!.companyName!.isNotEmpty
                ? '${_stats!.companyName} — Sovereign Dashboard'
                : 'Security Dashboard',
            subtitle: 'Air-Gapped Private Knowledge Vault · ${DateFormat('EEEE, MMM d yyyy').format(DateTime.now())}',
            action: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _licenseBtn(),
                _headerChip(Icons.circle, DS.emerald, 'System Online'),
                _refreshBtn(),
              ],
            ),
          ),
          const SizedBox(height: DS.s16),

          if (_licenseDaysRemaining != null && _licenseDaysRemaining! <= 45) ...[
            _buildLicenseExpirationBanner(),
            const SizedBox(height: DS.s16),
          ],

          if (_loading)  _buildShimmer()
          else if (_error != null) _buildError()
          else if (_stats != null) _buildContent(),
        ]),
      ),
    );
  }

  Widget _buildContent() {
    final s = _stats!;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // ── Stat cards row ──
      _buildStatsGrid(s),
      const SizedBox(height: DS.s24),

      // ── Charts row ──
      LayoutBuilder(builder: (_, c) {
        final wide = c.maxWidth > 800;
        return wide
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 3, child: _buildPieChart(s)),
                const SizedBox(width: DS.s16),
                Expanded(flex: 4, child: _buildBarChart(s)),
              ])
            : Column(children: [
                _buildPieChart(s),
                const SizedBox(height: DS.s16),
                _buildBarChart(s),
              ]);
      }),
      const SizedBox(height: DS.s24),

      // ── Bottom row ──
      LayoutBuilder(builder: (_, c) {
        final wide = c.maxWidth > 800;
        return wide
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: _buildSecurityHealth(s)),
                const SizedBox(width: DS.s16),
                Expanded(child: _buildModuleStatus()),
              ])
            : Column(children: [
                _buildSecurityHealth(s),
                const SizedBox(height: DS.s16),
                _buildModuleStatus(),
              ]);
      }),
    ]);
  }

  Widget _buildStatsGrid(DashboardStats s) {
    final cards = [
      (s.totalUsers,       'Total Users',       Icons.people_rounded,      DS.primary,  'Across all departments'),
      (s.totalDocuments,   'Documents',         Icons.description_rounded, DS.emerald,  'In knowledge base'),
      (s.totalQueries,     'Total Queries',     Icons.search_rounded,      DS.cyan,     'All time'),
      (s.blockedQueries,   'Blocked Queries',   Icons.gpp_bad_rounded,     DS.rose,     'Injection attempts'),
      (s.flaggedResponses, 'Flagged Responses', Icons.flag_rounded,        DS.amber,    'Low faithfulness'),
      (s.activeAlerts,     'Active Alerts',     Icons.warning_rounded,
        s.activeAlerts > 0 ? DS.rose : DS.emerald, 'Needs attention'),
    ];

    return LayoutBuilder(builder: (_, c) {
      final cols = c.maxWidth > 1000 ? 3 : c.maxWidth > 600 ? 2 : 1;
      if (cols == 1) {
        return Column(
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              AnimatedStatCard(
                title: cards[i].$2,
                value: cards[i].$1,
                icon: cards[i].$3,
                color: cards[i].$4,
                subtitle: cards[i].$5,
              ),
              if (i < cards.length - 1) const SizedBox(height: DS.s12),
            ],
          ],
        );
      }
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          crossAxisSpacing: DS.s16,
          mainAxisSpacing: DS.s16,
          mainAxisExtent: 210,
        ),
        itemCount: cards.length,
        itemBuilder: (_, i) {
          final card = cards[i];
          return AnimatedStatCard(
            title: card.$2,
            value: card.$1,
            icon: card.$3,
            color: card.$4,
            subtitle: card.$5,
          );
        },
      );
    });
  }

  /// Distributes integer percentages with largest remainder so displayed slices sum to 100%.
  List<int> _percentSplit(List<int> counts) {
    final total = counts.fold(0, (a, b) => a + b);
    if (total <= 0) return List.filled(counts.length, 0);
    final exact = counts.map((c) => (c * 100) / total).toList();
    final floored = exact.map((e) => e.floor()).toList();
    var remainder = 100 - floored.fold(0, (a, b) => a + b);
    final order = List.generate(counts.length, (i) => i)
      ..sort((a, b) => (exact[b] - floored[b]).compareTo(exact[a] - floored[a]));
    for (final idx in order) {
      if (remainder <= 0) break;
      if (counts[idx] > 0) {
        floored[idx] += 1;
        remainder -= 1;
      }
    }
    return floored;
  }

  Widget _buildPieChart(DashboardStats s) {
    final blocked = s.blockedQueries.clamp(0, s.totalQueries);
    final nonBlocked = (s.totalQueries - blocked).clamp(0, s.totalQueries);
    final flagged = s.flaggedResponses.clamp(0, nonBlocked);
    final safe = (nonBlocked - flagged).clamp(0, s.totalQueries);
    final pcts = _percentSplit([safe, blocked, flagged]);

    return SurfaceCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: DS.primarySolid,
              borderRadius: BorderRadius.circular(DS.r8),
            ),
            child: const Icon(Icons.donut_large, color: Colors.white, size: 16),
          ),
          const SizedBox(width: 10),
          Text('Query Breakdown', style: DS.heading3),
        ]),
        const SizedBox(height: 20),
        SizedBox(
          height: 180,
          child: s.totalQueries == 0
              ? Center(child: Text('No queries yet', style: DS.caption))
              : PieChart(PieChartData(
                  sectionsSpace: 3,
                  centerSpaceRadius: 48,
                  sections: [
                    if (safe > 0) PieChartSectionData(
                      value: safe.toDouble(),
                      color: DS.emerald,
                      title: '${pcts[0]}%',
                      radius: 56,
                      titleStyle: GoogleFonts.inter(
                        fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white,
                      ),
                    ),
                    if (blocked > 0) PieChartSectionData(
                      value: blocked.toDouble(),
                      color: DS.rose,
                      title: '${pcts[1]}%',
                      radius: 56,
                      titleStyle: GoogleFonts.inter(
                        fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white,
                      ),
                    ),
                    if (flagged > 0) PieChartSectionData(
                      value: flagged.toDouble(),
                      color: DS.amber,
                      title: '${pcts[2]}%',
                      radius: 56,
                      titleStyle: GoogleFonts.inter(
                        fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white,
                      ),
                    ),
                  ],
                )),
        ),
        const SizedBox(height: 16),
        Wrap(spacing: 12, runSpacing: 8, children: [
          _legend(DS.emerald, 'Safe ($safe)'),
          _legend(DS.rose, 'Blocked ($blocked)'),
          if (flagged > 0) _legend(DS.amber, 'Flagged ($flagged)'),
        ]),
      ]),
    );
  }

  Widget _buildBarChart(DashboardStats s) {
    // Simulated distribution data for visual demonstration
    final values = [
      s.totalDocuments.toDouble(),
      s.totalUsers.toDouble(),
      (s.totalQueries / 2).clamp(0, 999).toDouble(),
      s.blockedQueries.toDouble(),
      s.flaggedResponses.toDouble(),
      s.activeAlerts.toDouble(),
    ];
    final labels = ['Docs', 'Users', 'Queries', 'Blocked', 'Flagged', 'Alerts'];
    final colors = [DS.cyan, DS.primary, DS.emerald, DS.rose, DS.amber, DS.secondary];

    return SurfaceCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: DS.emerald,
              borderRadius: BorderRadius.circular(DS.r8),
            ),
            child: const Icon(Icons.bar_chart_rounded, color: Colors.white, size: 16),
          ),
          const SizedBox(width: 10),
          Text('System Metrics', style: DS.heading3),
        ]),
        const SizedBox(height: 24),
        SizedBox(
          height: 180,
          child: BarChart(BarChartData(
            alignment: BarChartAlignment.spaceAround,
            maxY: (values.fold(0.0, (a, b) => a > b ? a : b) * 1.3).clamp(5, double.infinity),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              getDrawingHorizontalLine: (_) => const FlLine(
                color: DS.border, strokeWidth: 1, dashArray: [4, 4],
              ),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(sideTitles: SideTitles(
                showTitles: true, reservedSize: 28,
                getTitlesWidget: (v, _) {
                  final i = v.toInt();
                  if (i < 0 || i >= labels.length) return const SizedBox();
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(labels[i], style: GoogleFonts.inter(
                      fontSize: 10, color: DS.textSecondary,
                    )),
                  );
                },
              )),
            ),
            barGroups: List.generate(values.length, (i) => BarChartGroupData(
              x: i,
              barRods: [BarChartRodData(
                toY: values[i].clamp(0, double.infinity),
                width: 28,
                borderRadius: BorderRadius.circular(6),
                color: colors[i],
              )],
            )),
          )),
        ),
      ]),
    );
  }

  Widget _buildSecurityHealth(DashboardStats s) {
    final total = s.totalQueries == 0 ? 1 : s.totalQueries;
    final blockRate = s.blockedQueries / total;
    final flagRate  = s.flaggedResponses / total;
    final healthScore = ((1 - blockRate) * (1 - flagRate) * 100).clamp(0, 100).round();

    final healthColor = healthScore >= 80
        ? DS.emerald : healthScore >= 50 ? DS.amber : DS.rose;
    final healthLabel = healthScore >= 80 ? 'Excellent' : healthScore >= 50 ? 'Moderate' : 'At Risk';

    return SurfaceCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: healthColor.withOpacity(0.15),
              borderRadius: BorderRadius.circular(DS.r8),
              border: Border.all(color: healthColor.withOpacity(0.3)),
            ),
            child: Icon(Icons.health_and_safety_outlined, color: healthColor, size: 16),
          ),
          const SizedBox(width: 10),
          Text('Security Health', style: DS.heading3),
        ]),
        const SizedBox(height: 20),

        Row(children: [
          SizedBox(
            width: 90, height: 90,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox(
                width: 90, height: 90,
                child: CircularProgressIndicator(
                  value: healthScore / 100,
                  strokeWidth: 8,
                  backgroundColor: DS.border,
                  color: healthColor,
                  strokeCap: StrokeCap.round,
                ),
              ),
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text('$healthScore', style: GoogleFonts.inter(
                  fontSize: 22, fontWeight: FontWeight.w800, color: healthColor,
                )),
                Text('/ 100', style: GoogleFonts.inter(fontSize: 10, color: DS.textSecondary)),
              ]),
            ]),
          ),
          const SizedBox(width: 20),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            StatusChip(
              label: healthLabel,
              color: healthColor,
              icon: healthScore >= 80 ? Icons.check_circle_outline : Icons.warning_amber_outlined,
            ),
            const SizedBox(height: 12),
            _healthRow('Block Rate', '${(blockRate * 100).toStringAsFixed(1)}%',
                blockRate < 0.05 ? DS.emerald : DS.rose),
            _healthRow('Flag Rate', '${(flagRate * 100).toStringAsFixed(1)}%',
                flagRate < 0.1 ? DS.emerald : DS.amber),
            _healthRow('Active Alerts', '${s.activeAlerts}',
                s.activeAlerts == 0 ? DS.emerald : DS.rose),
          ])),
        ]),
      ]),
    );
  }

  Widget _buildModuleStatus() {
    return SurfaceCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: DS.primarySolid,
              borderRadius: BorderRadius.circular(DS.r8),
            ),
            child: const Icon(Icons.memory_rounded, color: Colors.white, size: 16),
          ),
          const SizedBox(width: 10),
          Text('AI Pipeline Status', style: DS.heading3),
        ]),
        const SizedBox(height: 20),
        ...[
          (Icons.search_rounded,        DS.cyan,     'Hybrid Retrieval',      'BM25 + Semantic + RRF',   true),
          (Icons.smart_toy_outlined,    DS.primary,  'LLM Engine',            'qwen2.5:3b via Ollama',   true),
          (Icons.security_outlined,     DS.secondary,'Injection Detector',    'Pattern + ML classifier', true),
          (Icons.fact_check_outlined,   DS.emerald,  'Hallucination Guard',   'Faithfulness scoring',    true),
          (Icons.notifications_outlined,DS.amber,    'Behavioral Alerting',   '24h sliding window',      true),
        ].map((m) => _moduleRow(m.$1, m.$2, m.$3, m.$4, m.$5)),
      ]),
    );
  }

  Widget _moduleRow(IconData icon, Color color, String name, String detail, bool active) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(DS.r8),
          ),
          child: Icon(icon, color: color, size: 14),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: GoogleFonts.inter(
            fontSize: 13, fontWeight: FontWeight.w500, color: DS.textPrimary,
          )),
          Text(detail, style: GoogleFonts.inter(fontSize: 11, color: DS.textSecondary)),
        ])),
        Container(
          width: 7, height: 7,
          decoration: BoxDecoration(
            color: active ? DS.emerald : DS.rose,
            shape: BoxShape.circle,
          ),
        ),
      ]),
    );
  }

  Widget _healthRow(String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Expanded(child: Text(label, style: DS.caption)),
        Text(value, style: GoogleFonts.inter(
          fontSize: 13, fontWeight: FontWeight.w700, color: color,
        )),
      ]),
    );
  }

  Widget _legend(Color color, String label) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 10, height: 10,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
      ),
      const SizedBox(width: 5),
      Text(label, style: DS.caption),
    ]);
  }

  Widget _headerChip(IconData icon, Color color, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(DS.r24),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 6, height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: GoogleFonts.inter(
          fontSize: 11, fontWeight: FontWeight.w600, color: color,
        )),
      ]),
    );
  }

  Widget _refreshBtn() => RefreshIconButton(onTap: _load);

  Widget _buildShimmer() {
    return LayoutBuilder(builder: (_, c) {
      if (c.maxWidth <= 600) {
        return Column(
          children: [
            for (var i = 0; i < 4; i++) ...[
              const ShimmerBox(height: 150),
              if (i < 3) const SizedBox(height: DS.s12),
            ],
            const SizedBox(height: DS.s16),
            const ShimmerBox(height: 240),
          ],
        );
      }
      final cols = c.maxWidth > 1000 ? 3 : 2;
      return Column(children: [
        GridView.count(
          crossAxisCount: cols, shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: DS.s16, mainAxisSpacing: DS.s16, childAspectRatio: 1.9,
          children: List.generate(6, (_) => const ShimmerBox(height: double.infinity)),
        ),
        const SizedBox(height: DS.s24),
        Row(children: const [
          Expanded(flex: 3, child: ShimmerBox(height: 280)),
          SizedBox(width: DS.s16),
          Expanded(flex: 4, child: ShimmerBox(height: 280)),
        ]),
      ]);
    });
  }

  Widget _buildLicenseExpirationBanner() {
    final isExpired = (_licenseDaysRemaining ?? 0) <= 0;
    final color = isExpired ? DS.rose : DS.amber;
    final headerText = isExpired
        ? '${(_licenseTier ?? 'ENTERPRISE').toUpperCase()} LICENSE EXPIRED'
        : '${(_licenseTier ?? 'ENTERPRISE').toUpperCase()} RENEWAL NOTICE: $_licenseDaysRemaining DAYS REMAINING';
    final subText = isExpired
        ? 'Your organization license period has concluded. Contact platform owner Faizan Haider (faizan@docscope.app) to receive your renewal key.'
        : 'Maintain uninterrupted document AI access. Contact platform owner Faizan Haider to renew your annual license.';

    return LayoutBuilder(builder: (_, c) {
      final isNarrow = c.maxWidth < 520;
      final btn = ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        icon: const Icon(Icons.key_rounded, size: 14),
        label: Text('Renew Key', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700)),
        onPressed: _showLicenseDialog,
      );
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(DS.r12),
          border: Border.all(color: color.withOpacity(0.4)),
        ),
        child: isNarrow
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(isExpired ? Icons.lock_clock_rounded : Icons.hourglass_bottom_rounded, color: color, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(headerText, style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  Text(subText, style: GoogleFonts.inter(fontSize: 11, color: DS.textSecondary)),
                  const SizedBox(height: 10),
                  btn,
                ],
              )
            : Row(
                children: [
                  Icon(isExpired ? Icons.lock_clock_rounded : Icons.hourglass_bottom_rounded, color: color, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(headerText, style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
                        Text(subText, style: GoogleFonts.inter(fontSize: 11, color: DS.textSecondary)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  btn,
                ],
              ),
      );
    });
  }

  Widget _licenseBtn() {
    return InkWell(
      onTap: _showLicenseDialog,
      borderRadius: BorderRadius.circular(DS.r8),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: DS.indigo.withOpacity(0.12),
          borderRadius: BorderRadius.circular(DS.r8),
          border: Border.all(color: DS.indigo.withOpacity(0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.key_rounded, size: 14, color: DS.indigo),
            const SizedBox(width: 6),
            Text(
              'License & Quotas',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showLicenseDialog() {
    showDialog<bool>(
      context: context,
      builder: (ctx) => const _LicenseDialog(),
    ).then((updated) {
      if (updated == true) {
        _load();
      }
    });
  }

  Widget _buildError() {
    return ErrorRetryCard(message: _error!, onRetry: _load);
  }
}

class _LicenseDialog extends StatefulWidget {
  const _LicenseDialog();

  @override
  State<_LicenseDialog> createState() => _LicenseDialogState();
}

class _LicenseDialogState extends State<_LicenseDialog> {
  final _keyCtrl = TextEditingController();
  bool _loading = true;
  bool _activating = false;
  String? _error;
  String? _success;
  Map<String, dynamic>? _licInfo;

  @override
  void initState() {
    super.initState();
    _fetchStatus();
  }

  @override
  void dispose() {
    _keyCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchStatus() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ApiService.getLicenseStatus();
      if (!mounted) return;
      setState(() {
        _licInfo = res;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(e);
        _loading = false;
      });
    }
  }

  Future<void> _activate() async {
    final key = _keyCtrl.text.trim();
    if (key.isEmpty) return;

    setState(() {
      _activating = true;
      _error = null;
      _success = null;
    });

    try {
      final res = await ApiService.activateLicense(key);
      if (!mounted) return;
      setState(() {
        _activating = false;
        _success = res['message'] ?? 'License successfully activated!';
        _keyCtrl.clear();
      });
      await _fetchStatus();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _activating = false;
        _error = friendlyErrorMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: DS.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DS.r16),
        side: const BorderSide(color: DS.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: Padding(
          padding: const EdgeInsets.all(DS.s24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: DS.indigo.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(DS.r8),
                    ),
                    child: const Icon(Icons.verified_user_rounded, color: DS.indigo, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Commercial License Portal',
                          style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                        Text(
                          'Air-Gapped Cryptographic License Management',
                          style: GoogleFonts.inter(fontSize: 12, color: DS.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20, color: DS.textMuted),
                    onPressed: () => Navigator.pop(context, _success != null),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (_loading)
                const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator(color: DS.indigo)))
              else if (_licInfo != null) ...[
                // License status card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: DS.surface,
                    borderRadius: BorderRadius.circular(DS.r12),
                    border: Border.all(color: DS.border),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Company', style: GoogleFonts.inter(fontSize: 12, color: DS.textMuted)),
                          Text(
                            _licInfo!['company_name'] ?? 'Your Company',
                            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('License Tier', style: GoogleFonts.inter(fontSize: 12, color: DS.textMuted)),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: DS.emerald.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: DS.emerald.withOpacity(0.4)),
                            ),
                            child: Text(
                              (_licInfo!['tier'] ?? 'Trial').toString().toUpperCase(),
                              style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: DS.emerald),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Documents Indexed', style: GoogleFonts.inter(fontSize: 12, color: DS.textMuted)),
                          Text(
                            '${_licInfo!['current_docs'] ?? 0} / ${_licInfo!['max_docs'] ?? 50}',
                            style: GoogleFonts.inter(fontSize: 12, color: DS.textPrimary),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('User Accounts', style: GoogleFonts.inter(fontSize: 12, color: DS.textMuted)),
                          Text(
                            '${_licInfo!['current_users'] ?? 0} / ${_licInfo!['max_users'] ?? 5}',
                            style: GoogleFonts.inter(fontSize: 12, color: DS.textPrimary),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Activate / Upgrade License Key',
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _keyCtrl,
                  style: GoogleFonts.jetBrainsMono(fontSize: 12, color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Paste DOCSCOPE-... license key',
                    hintStyle: GoogleFonts.inter(fontSize: 12, color: DS.textMuted),
                    filled: true,
                    fillColor: DS.surface,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(DS.r8),
                      borderSide: const BorderSide(color: DS.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(DS.r8),
                      borderSide: const BorderSide(color: DS.indigo),
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!, style: GoogleFonts.inter(fontSize: 12, color: DS.rose)),
                ],
                if (_success != null) ...[
                  const SizedBox(height: 8),
                  Text(_success!, style: GoogleFonts.inter(fontSize: 12, color: DS.emerald)),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: DS.indigo,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(DS.r8)),
                    ),
                    onPressed: _activating ? null : _activate,
                    child: _activating
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Text('Activate License Key', style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: Colors.white)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

