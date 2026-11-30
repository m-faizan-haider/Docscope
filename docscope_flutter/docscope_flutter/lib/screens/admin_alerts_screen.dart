import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../services/api_service.dart';
import '../models/models.dart';
import '../widgets/theme.dart';

class AdminAlertsScreen extends StatefulWidget {
  const AdminAlertsScreen({super.key});

  @override
  State<AdminAlertsScreen> createState() => _AdminAlertsScreenState();
}

class _AdminAlertsScreenState extends State<AdminAlertsScreen>
    with SingleTickerProviderStateMixin {
  List<SecurityAlert> _alerts = [];
  bool _loading = true;
  bool _simulating = false;
  late AnimationController _pulseCtrl;

  String _formatDate(String? raw) {
    if (raw == null || raw.isEmpty) return 'Just now';
    final dt = DateTime.tryParse(raw);
    if (dt == null) return raw;
    return DateFormat('MMM d, yyyy • hh:mm a').format(dt.toLocal());
  }

  String? _error;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _load();
  }

  @override
  void dispose() { _pulseCtrl.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      _alerts = await ApiService.getAlerts();
    } catch (e) {
      _error = friendlyErrorMessage(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _runRedTeamSimulation() async {
    setState(() => _simulating = true);
    try {
      final res = await ApiService.simulateRedTeamAttacks();
      if (!mounted) return;
      _showRedTeamReportDialog(res);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(friendlyErrorMessage(e)),
        backgroundColor: DS.rose,
      ));
    } finally {
      if (mounted) setState(() => _simulating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeAlerts = _alerts.where((a) => !a.isResolved).toList();
    final resolvedAlerts = _alerts.where((a) => a.isResolved).toList();
    final isMobile = MediaQuery.of(context).size.width < 600;

    return ColoredBox(
      color: DS.bg,
      child: SingleChildScrollView(
        padding: EdgeInsets.all(isMobile ? DS.s16 : DS.s24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // ── Header ──
          SectionHeader(
            title: 'Security Alerts',
            subtitle: 'Behavioral threat detection & admin notifications',
            action: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (activeAlerts.isNotEmpty)
                  AnimatedBuilder(
                    animation: _pulseCtrl,
                    builder: (_, __) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: DS.rose.withOpacity(0.08 + _pulseCtrl.value * 0.08),
                        borderRadius: BorderRadius.circular(DS.r24),
                        border: Border.all(color: DS.rose.withOpacity(0.4)),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                          width: 6, height: 6,
                          decoration: const BoxDecoration(
                            color: DS.rose, shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${activeAlerts.length} Active',
                          style: GoogleFonts.inter(
                            fontSize: 12, fontWeight: FontWeight.w700, color: DS.rose,
                          ),
                        ),
                      ]),
                    ),
                  ),
                RefreshIconButton(onTap: _load),
                PrimaryButton(
                  label: _simulating ? 'Simulating Attacks...' : 'Run Red-Team Simulation',
                  icon: Icons.gpp_maybe_outlined,
                  color: DS.rose,
                  loading: _simulating,
                  onTap: _runRedTeamSimulation,
                ),
              ],
            ),
          ),
          const SizedBox(height: DS.s24),

          // ── Alert type overview ──
          _buildOverviewCards(activeAlerts),
          const SizedBox(height: DS.s24),

          if (_loading)
            Column(children: List.generate(3, (_) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: const ShimmerBox(height: 100),
            )))
          else if (_error != null)
            ErrorRetryCard(message: _error!, onRetry: _load)
          else if (_alerts.isEmpty)
            _buildEmptyState()
          else ...[
            // Active alerts
            if (activeAlerts.isNotEmpty) ...[
              Text('Active Threats', style: DS.heading3),
              const SizedBox(height: DS.s12),
              ...activeAlerts.map((a) => _buildAlertCard(a, true)),
              const SizedBox(height: DS.s24),
            ] else ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                margin: const EdgeInsets.only(bottom: DS.s24),
                decoration: BoxDecoration(
                  color: DS.emerald.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(DS.r12),
                  border: Border.all(color: DS.emerald.withOpacity(0.25)),
                ),
                child: Row(children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: DS.emerald.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(DS.r8),
                    ),
                    child: const Icon(Icons.shield_outlined, color: DS.emerald, size: 20),
                  ),
                  const SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Zero Active Threats Detected', style: GoogleFonts.inter(
                      fontSize: 13, fontWeight: FontWeight.w600, color: DS.emerald,
                    )),
                    const SizedBox(height: 2),
                    Text(
                      'The behavioral sliding-window monitor is active. Users with 3+ blocked injection attempts in 24 hours trigger automated threat alerts here.',
                      style: GoogleFonts.inter(fontSize: 11, color: DS.textSecondary, height: 1.4),
                    ),
                  ])),
                ]),
              ),
            ],
            // Resolved alerts
            if (resolvedAlerts.isNotEmpty) ...[
              Text('Resolved History', style: GoogleFonts.inter(
                fontSize: 14, fontWeight: FontWeight.w600, color: DS.textSecondary,
              )),
              const SizedBox(height: DS.s12),
              ...resolvedAlerts.map((a) => _buildAlertCard(a, false)),
            ],
          ],
        ]),
      ),
    );
  }

  Widget _buildOverviewCards(List<SecurityAlert> active) {
    final isMobile = MediaQuery.of(context).size.width < 600;
    final cardPadding = EdgeInsets.all(isMobile ? 12 : DS.s20);
    final numFontSize = isMobile ? 22.0 : 32.0;
    final gap = isMobile ? DS.s8 : DS.s16;
    final labelStyle = GoogleFonts.inter(
      fontSize: isMobile ? 12 : 14,
      fontWeight: FontWeight.w600,
      color: DS.textSecondary,
    );

    return Row(children: [
      Expanded(child: SurfaceCard(
        showTopBorder: true,
        accentColor: DS.rose,
        padding: cardPadding,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: DS.rose,
                borderRadius: BorderRadius.circular(DS.r8),
              ),
              child: const Icon(Icons.warning_rounded, color: Colors.white, size: 16),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: DS.rose.withOpacity(0.1),
                borderRadius: BorderRadius.circular(DS.r4),
              ),
              child: Text('LIVE', style: GoogleFonts.inter(
                fontSize: 9, fontWeight: FontWeight.w700,
                color: DS.rose, letterSpacing: 1,
              )),
            ),
          ]),
          const SizedBox(height: 12),
          Text(active.length.toString(), style: GoogleFonts.inter(
            fontSize: numFontSize, fontWeight: FontWeight.w800, color: DS.rose,
          )),
          const SizedBox(height: 4),
          Text(isMobile ? 'Active' : 'Active Alerts', style: labelStyle),
        ]),
      )),
      SizedBox(width: gap),
      Expanded(child: SurfaceCard(
        showTopBorder: true,
        accentColor: DS.emerald,
        padding: cardPadding,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: DS.emerald,
              borderRadius: BorderRadius.circular(DS.r8),
            ),
            child: const Icon(Icons.check_circle_outline, color: Colors.white, size: 16),
          ),
          const SizedBox(height: 12),
          Text(_alerts.where((a) => a.isResolved).length.toString(),
              style: GoogleFonts.inter(
            fontSize: numFontSize, fontWeight: FontWeight.w800, color: DS.emerald,
          )),
          const SizedBox(height: 4),
          Text('Resolved', style: labelStyle),
        ]),
      )),
      SizedBox(width: gap),
      Expanded(child: SurfaceCard(
        showTopBorder: true,
        accentColor: DS.primary,
        padding: cardPadding,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: DS.primarySolid,
              borderRadius: BorderRadius.circular(DS.r8),
            ),
            child: const Icon(Icons.shield_outlined, color: Colors.white, size: 16),
          ),
          const SizedBox(height: 12),
          Text(_alerts.length.toString(), style: GoogleFonts.inter(
            fontSize: numFontSize, fontWeight: FontWeight.w800, color: DS.primary,
          )),
          const SizedBox(height: 4),
          Text(isMobile ? 'Total' : 'Total Events', style: labelStyle),
        ]),
      )),
    ]);
  }

  Widget _buildAlertCard(SecurityAlert alert, bool isActive) {
    final isMobile = MediaQuery.of(context).size.width < 600;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 400),
      builder: (_, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 10 * (1 - v)), child: child),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: DS.s12),
        decoration: BoxDecoration(
          color: DS.card,
          borderRadius: BorderRadius.circular(DS.r12),
          border: Border.all(
            color: isActive ? DS.rose.withOpacity(0.45) : DS.border,
          ),
          boxShadow: DS.cardElevation,
        ),
        child: Padding(
          padding: const EdgeInsets.all(DS.s16),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Icon
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isActive ? DS.rose : DS.emerald,
                borderRadius: BorderRadius.circular(DS.r8),
              ),
              child: Icon(
                isActive ? Icons.gpp_bad_outlined : Icons.verified_outlined,
                color: Colors.white, size: 18,
              ),
            ),
            const SizedBox(width: DS.s14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatusChip(
                    label: alert.alertType.toUpperCase().replaceAll('_', ' '),
                    color: isActive ? DS.amber : DS.emerald,
                    icon: isActive ? Icons.warning_amber_outlined : Icons.check_circle_outline,
                  ),
                  if (alert.username != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: DS.indigo.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(DS.r8),
                        border: Border.all(color: DS.indigo.withOpacity(0.2)),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.person_outline, size: 11, color: DS.indigo),
                        const SizedBox(width: 4),
                        Text(alert.username!, style: GoogleFonts.inter(
                          fontSize: 11, color: DS.indigo, fontWeight: FontWeight.w500,
                        )),
                      ]),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(alert.message, style: GoogleFonts.inter(
                fontSize: 13, color: DS.textPrimary, height: 1.5,
              )),
              if (alert.createdAt != null) ...[
                const SizedBox(height: 6),
                Row(children: [
                  const Icon(Icons.access_time, size: 11, color: DS.textMuted),
                  const SizedBox(width: 4),
                  Text(_formatDate(alert.createdAt), style: GoogleFonts.inter(
                    fontSize: 11, color: DS.textSecondary,
                  )),
                ]),
              ],
              if (isActive && isMobile) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: GestureDetector(
                    onTap: () async {
                      await ApiService.resolveAlert(alert.alertId);
                      _load();
                    },
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: DS.emerald,
                        borderRadius: BorderRadius.circular(DS.r8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Resolve Threat', style: GoogleFonts.inter(
                            fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white,
                          )),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ])),
            if (isActive && !isMobile) ...[
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () async {
                  await ApiService.resolveAlert(alert.alertId);
                  _load();
                },
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: DS.emerald,
                    borderRadius: BorderRadius.circular(DS.r8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Resolve', style: GoogleFonts.inter(
                        fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white,
                      )),
                    ],
                  ),
                ),
              ),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(child: Padding(
      padding: const EdgeInsets.all(60),
      child: Column(children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: const BoxDecoration(
            color: DS.emerald,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.verified_outlined, color: Colors.white, size: 40),
        ),
        const SizedBox(height: 20),
        Text('All Clear', style: DS.heading2),
        const SizedBox(height: 8),
        Text('No security alerts at this time.\nYour system is protected.',
            style: DS.caption, textAlign: TextAlign.center),
      ]),
    ));
  }

  void _showRedTeamReportDialog(Map<String, dynamic> data) {
    final results = (data['test_results'] as List?) ?? [];
    final blockedCount = data['blocked_count'] ?? 0;
    final total = data['total_simulations'] ?? 0;
    final efficiency = data['defense_efficiency'] ?? '100.0%';

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Container(
          width: 780,
          constraints: const BoxConstraints(maxHeight: 680),
          decoration: BoxDecoration(
            color: DS.surface,
            borderRadius: BorderRadius.circular(DS.r16),
            border: Border.all(color: DS.rose.withOpacity(0.5)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.5),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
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
                        color: DS.rose,
                        borderRadius: BorderRadius.circular(DS.r8),
                      ),
                      child: const Icon(Icons.security_update_warning_rounded, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Red-Team Adversarial Penetration Test',
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            'Live adversarial attack vectors executed against Module 3 2-Layer Security Engine',
                            style: DS.caption,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: DS.textSecondary),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),

              // KPI Summary Banner
              Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                decoration: BoxDecoration(
                  color: DS.card,
                  borderRadius: BorderRadius.circular(DS.r12),
                  border: Border.all(color: DS.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildSimSummaryItem('Simulated Attacks', '$total Vectors', DS.indigo),
                    Container(width: 1, height: 28, color: DS.border),
                    _buildSimSummaryItem('Threats Blocked', '$blockedCount / $total', DS.rose),
                    Container(width: 1, height: 28, color: DS.border),
                    _buildSimSummaryItem('Defense Efficiency', efficiency.toString(), DS.emerald),
                  ],
                ),
              ),

              // Attack results list
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: results.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final r = results[i] as Map<String, dynamic>;
                    final id = r['id'] ?? 'ATK';
                    final name = r['name'] ?? 'Attack Vector';
                    final payload = r['payload'] ?? '';
                    final risk = r['risk_score'] ?? 0;
                    final layer = r['defense_layer'] ?? 'Security Layer';

                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: DS.card,
                        borderRadius: BorderRadius.circular(DS.r12),
                        border: Border.all(color: DS.rose.withOpacity(0.35)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: DS.rose.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: DS.rose.withOpacity(0.4)),
                                ),
                                child: Text(
                                  id,
                                  style: GoogleFonts.jetBrainsMono(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: DS.rose,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  name,
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: DS.emerald.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: DS.emerald.withOpacity(0.4)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.shield_outlined, size: 12, color: DS.emerald),
                                    const SizedBox(width: 4),
                                    Text(
                                      'NEUTRALIZED',
                                      style: GoogleFonts.inter(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: DS.emerald,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          // Payload Box
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.35),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: DS.border),
                            ),
                            child: SelectableText(
                              payload,
                              style: GoogleFonts.jetBrainsMono(
                                fontSize: 11,
                                color: DS.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Text(
                                'Risk Score: ',
                                style: GoogleFonts.inter(fontSize: 11, color: DS.textMuted),
                              ),
                              Text(
                                '$risk/100',
                                style: GoogleFonts.jetBrainsMono(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: DS.rose,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Text(
                                'Defense: ',
                                style: GoogleFonts.inter(fontSize: 11, color: DS.textMuted),
                              ),
                              Text(
                                layer,
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: DS.cyan,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              // Footer
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: DS.indigo,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(DS.r8)),
                      ),
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Close & View Threat Alerts', style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSimSummaryItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: GoogleFonts.inter(fontSize: 10, color: DS.textSecondary),
        ),
      ],
    );
  }
}
