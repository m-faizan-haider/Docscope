import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fl_chart/fl_chart.dart';
import '../services/api_service.dart';
import '../models/models.dart';
import '../widgets/theme.dart';


class OwnerDashboardScreen extends StatefulWidget {
  final Function(int)? onNavigateTab;
  const OwnerDashboardScreen({super.key, this.onNavigateTab});

  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  OwnerOverviewStats? _stats;
  List<CompanyTenant> _recentCompanies = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final statsFuture = ApiService.getOwnerOverview();
      final companiesFuture = ApiService.getOwnerCompanies();
      final results = await Future.wait([statsFuture, companiesFuture]);
      _stats = results[0] as OwnerOverviewStats;
      _recentCompanies = results[1] as List<CompanyTenant>;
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            SectionHeader(
              title: 'Master Command Center',
              subtitle:
                  'Global SaaS telemetry across all company tenants  ·  Platform Owner: ${ApiService.username}',
              action: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: DS.emerald.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(DS.r8),
                      border: Border.all(color: DS.emerald.withOpacity(0.4)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: DS.emerald,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'God-Mode Active',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: DS.emerald,
                          ),
                        ),
                      ],
                    ),
                  ),
                  RefreshIconButton(
                    onTap: _load,
                    tooltip: 'Refresh Telemetry',
                  ),
                ],
              ),
            ),
            const SizedBox(height: DS.s24),

            if (_loading)
              LayoutBuilder(builder: (_, c) {
                final cols = c.maxWidth > 900 ? 4 : c.maxWidth > 550 ? 2 : 1;
                return Column(children: [
                  GridView.count(
                    crossAxisCount: cols,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: DS.s16,
                    mainAxisSpacing: DS.s16,
                    childAspectRatio: cols == 1 ? 2.4 : 1.7,
                    children: List.generate(4, (_) => const ShimmerBox(height: double.infinity)),
                  ),
                  const SizedBox(height: DS.s24),
                  const ShimmerBox(height: 260),
                ]);
              })
            else if (_error != null)
              _buildError()
            else if (_stats != null) ...[
              _buildPrimaryGrid(_stats!),
              const SizedBox(height: DS.s24),
              _buildVisualChartsSection(_stats!, _recentCompanies),
              const SizedBox(height: DS.s24),
              _buildSecurityAndTenantSplit(_stats!),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildError() {
    return ErrorRetryCard(message: _error ?? 'Unknown error', onRetry: _load);
  }

  Widget _buildPrimaryGrid(OwnerOverviewStats s) {
    return LayoutBuilder(builder: (context, constraints) {
      final isWide = constraints.maxWidth > 900;
      final isMedium = constraints.maxWidth > 550;

      final cards = [
        _buildStatCard(
          title: 'Company Tenants',
          value: '${s.totalCompanies}',
          subtitle: '${s.activeCompanies} Active  ·  ${s.suspendedCompanies} Suspended',
          icon: Icons.domain_rounded,
          color: DS.cyan,
          badgeText: '${s.activeCompanies} ONLINE',
          badgeColor: DS.emerald,
          onTap: () => widget.onNavigateTab?.call(1),
        ),
        _buildStatCard(
          title: 'Total Users',
          value: '${s.totalUsers}',
          subtitle: 'Across all client companies',
          icon: Icons.people_alt_rounded,
          color: DS.indigo,
          badgeText: 'ORGANIZATIONAL',
          badgeColor: DS.indigo,
        ),
        _buildStatCard(
          title: 'Vault Documents',
          value: '${s.totalDocuments}',
          subtitle: 'Indexed in ChromaDB vector vaults',
          icon: Icons.folder_special_rounded,
          color: DS.violet,
          badgeText: 'EMBEDDED',
          badgeColor: DS.violet,
        ),
        _buildStatCard(
          title: 'Total AI Queries',
          value: '${s.totalQueries}',
          subtitle: 'Global RAG requests processed',
          icon: Icons.electric_bolt_rounded,
          color: DS.amber,
          badgeText: 'LIVE',
          badgeColor: DS.amber,
        ),
      ];

      if (isWide) {
        return Row(
          children: cards
              .map((c) => Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: c,
                    ),
                  ))
              .toList(),
        );
      } else if (isMedium) {
        return Column(
          children: [
            Row(
              children: [
                Expanded(child: cards[0]),
                const SizedBox(width: 12),
                Expanded(child: cards[1]),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: cards[2]),
                const SizedBox(width: 12),
                Expanded(child: cards[3]),
              ],
            ),
          ],
        );
      } else {
        return Column(
          children: cards
              .map((c) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: c,
                  ))
              .toList(),
        );
      }
    });
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
    required String badgeText,
    required Color badgeColor,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(DS.r12),
      child: SurfaceCard(
        showTopBorder: true,
        accentColor: color,
        padding: const EdgeInsets.all(DS.s20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(DS.r8),
                    border: Border.all(color: color.withOpacity(0.35)),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: DS.surface,
                    borderRadius: BorderRadius.circular(DS.r8),
                    border: Border.all(color: DS.border),
                  ),
                  child: Text(
                    badgeText,
                    style: GoogleFonts.inter(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: badgeColor,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 32,
                fontWeight: FontWeight.w700,
                color: DS.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(title, style: DS.caption),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: GoogleFonts.inter(
                fontSize: 11,
                color: DS.textSecondary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVisualChartsSection(OwnerOverviewStats s, List<CompanyTenant> companies) {
    return LayoutBuilder(builder: (context, constraints) {
      final isWide = constraints.maxWidth > 900;

      final planDistributionCard = _buildPlanDistributionChart(companies);
      final tenantVaultsCard = _buildTenantVaultsChart(companies);

      return isWide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 4, child: planDistributionCard),
                const SizedBox(width: DS.s16),
                Expanded(flex: 5, child: tenantVaultsCard),
              ],
            )
          : Column(
              children: [
                planDistributionCard,
                const SizedBox(height: DS.s16),
                tenantVaultsCard,
              ],
            );
    });
  }

  Widget _buildPlanDistributionChart(List<CompanyTenant> companies) {
    int trial = 0;
    int starter = 0;
    int pro = 0;
    int enterprise = 0;

    for (final c in companies) {
      final t = c.planTier.toLowerCase();
      if (t.contains('trial')) {
        trial++;
      } else if (t.contains('start')) {
        starter++;
      } else if (t.contains('ent')) {
        enterprise++;
      } else {
        pro++;
      }
    }
    final total = trial + starter + pro + enterprise;

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: DS.secondary.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.pie_chart_outline_rounded, color: DS.secondary, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SaaS Subscription Tiers',
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: DS.textPrimary,
                      ),
                    ),
                    Text(
                      '$total active tenant subscription${total == 1 ? "" : "s"}',
                      style: DS.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (total == 0)
            SizedBox(
              height: 190,
              child: Center(
                child: Text('No tenant companies registered yet.', style: DS.caption),
              ),
            )
          else ...[
            LayoutBuilder(builder: (_, c) {
              final chartWidget = PieChart(
                PieChartData(
                  sectionsSpace: 4,
                  centerSpaceRadius: 42,
                  sections: [
                    if (trial > 0)
                      PieChartSectionData(
                        value: trial.toDouble(),
                        title: '$trial',
                        titleStyle: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                        radius: 26,
                        color: DS.cyan,
                      ),
                    if (starter > 0)
                      PieChartSectionData(
                        value: starter.toDouble(),
                        title: '$starter',
                        titleStyle: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                        radius: 26,
                        color: DS.indigo,
                      ),
                    if (pro > 0)
                      PieChartSectionData(
                        value: pro.toDouble(),
                        title: '$pro',
                        titleStyle: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                        radius: 26,
                        color: DS.violet,
                      ),
                    if (enterprise > 0)
                      PieChartSectionData(
                        value: enterprise.toDouble(),
                        title: '$enterprise',
                        titleStyle: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                        radius: 26,
                        color: DS.amber,
                      ),
                  ],
                ),
              );
              final legendWidget = Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildTierLegendRow('Trial (Free)', trial, DS.cyan),
                  const SizedBox(height: 8),
                  _buildTierLegendRow('Starter (\$29/mo)', starter, DS.indigo),
                  const SizedBox(height: 8),
                  _buildTierLegendRow('Pro (\$99/mo)', pro, DS.violet),
                  const SizedBox(height: 8),
                  _buildTierLegendRow('Enterprise (Custom)', enterprise, DS.amber),
                ],
              );
              if (c.maxWidth < 400) {
                return Column(
                  children: [
                    SizedBox(height: 170, child: chartWidget),
                    const SizedBox(height: 16),
                    legendWidget,
                  ],
                );
              }
              return SizedBox(
                height: 190,
                child: Row(
                  children: [
                    Expanded(flex: 5, child: chartWidget),
                    const SizedBox(width: 12),
                    Expanded(flex: 6, child: legendWidget),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildTierLegendRow(String title, int count, Color color) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.inter(fontSize: 11, color: DS.textSecondary),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Text(
          '$count',
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ],
    );
  }

  Widget _buildTenantVaultsChart(List<CompanyTenant> companies) {
    final topList = companies.take(5).toList();

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: DS.cyan.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.bar_chart_rounded, color: DS.cyan, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tenant Knowledge Vault Volumes',
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: DS.textPrimary,
                      ),
                    ),
                    Text(
                      'Indexed Documents vs. Active Users',
                      style: DS.caption,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Wrap(
                spacing: 8,
                children: [
                  _buildLegendPill('Docs', DS.indigo),
                  _buildLegendPill('Users', DS.cyan),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (topList.isEmpty)
            SizedBox(
              height: 190,
              child: Center(
                child: Text('No tenant resource telemetry available yet.', style: DS.caption),
              ),
            )
          else
            SizedBox(
              height: 205,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: (topList.map((c) => c.totalDocuments > c.totalUsers ? c.totalDocuments : c.totalUsers).fold(0, (a, b) => a > b ? a : b) * 1.35).clamp(6, double.infinity).toDouble(),
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => DS.surface,
                      tooltipBorder: const BorderSide(color: DS.border),
                      tooltipRoundedRadius: DS.r8,
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final c = topList[group.x.toInt()];
                        final metric = rodIndex == 0 ? 'Docs: ${c.totalDocuments}' : 'Users: ${c.totalUsers}';
                        return BarTooltipItem(
                          '${c.name}\n$metric',
                          GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: DS.textPrimary,
                          ),
                        );
                      },
                    ),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => const FlLine(
                      color: DS.border,
                      strokeWidth: 1,
                      dashArray: [4, 4],
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (v, _) => Text(
                          v.toInt().toString(),
                          style: GoogleFonts.jetBrainsMono(fontSize: 10, color: DS.textMuted),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 38,
                        getTitlesWidget: (val, _) {
                          final idx = val.toInt();
                          if (idx < 0 || idx >= topList.length) return const SizedBox.shrink();
                          final name = topList[idx].name;
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Tooltip(
                              message: name,
                              child: SizedBox(
                                width: 84,
                                child: Text(
                                  name,
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  style: GoogleFonts.inter(
                                    fontSize: 9.5,
                                    color: DS.textSecondary,
                                    fontWeight: FontWeight.w600,
                                    height: 1.15,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  barGroups: List.generate(
                    topList.length,
                    (i) => BarChartGroupData(
                      x: i,
                      barsSpace: 6,
                      barRods: [
                        BarChartRodData(
                          toY: topList[i].totalDocuments.toDouble(),
                          width: 14,
                          borderRadius: BorderRadius.circular(4),
                          color: DS.indigo,
                        ),
                        BarChartRodData(
                          toY: topList[i].totalUsers.toDouble(),
                          width: 14,
                          borderRadius: BorderRadius.circular(4),
                          color: DS.cyan,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLegendPill(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600, color: DS.textSecondary),
        ),
      ],
    );
  }

  Widget _buildSecurityAndTenantSplit(OwnerOverviewStats s) {
    return LayoutBuilder(builder: (context, constraints) {
      final isWide = constraints.maxWidth > 850;

      final securityBox = SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: DS.rose.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.shield_rounded, color: DS.rose, size: 18),
                ),
                const SizedBox(width: 10),
                Text(
                  'Global Platform Security',
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: DS.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildSecurityRow(
              icon: Icons.block_rounded,
              label: 'Blocked Injections',
              value: '${s.totalBlocked}',
              color: DS.rose,
              desc: 'Adversarial prompt injection attempts prevented',
            ),
            const Divider(color: DS.border, height: 24),
            _buildSecurityRow(
              icon: Icons.warning_amber_rounded,
              label: 'Unresolved Alerts',
              value: '${s.totalAlerts}',
              color: DS.amber,
              desc: 'Suspicious activities requiring review',
            ),
            const Divider(color: DS.border, height: 24),
            _buildSecurityRow(
              icon: Icons.verified_user_rounded,
              label: 'Platform Integrity',
              value: '100%',
              color: DS.emerald,
              desc: 'Tenant isolation & RBAC validation active',
            ),
          ],
        ),
      );

      final tenantsBox = SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: DS.cyan.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.apartment_rounded, color: DS.cyan, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Registered Tenants',
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: DS.textPrimary,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => widget.onNavigateTab?.call(1),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 14),
                  label: const Text('All Tenants'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_recentCompanies.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    'No company tenants registered yet.',
                    style: DS.caption,
                  ),
                ),
              )
            else
              ..._recentCompanies.take(4).map((c) => _buildTenantTile(c)),
          ],
        ),
      );

      return isWide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 5, child: tenantsBox),
                const SizedBox(width: DS.s16),
                Expanded(flex: 4, child: securityBox),
              ],
            )
          : Column(
              children: [
                tenantsBox,
                const SizedBox(height: DS.s16),
                securityBox,
              ],
            );
    });
  }

  Widget _buildSecurityRow({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
    required String desc,
  }) {
    return Row(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: DS.textPrimary,
                ),
              ),
              Text(desc, style: DS.caption),
            ],
          ),
        ),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildTenantTile(CompanyTenant c) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: DS.surface,
        borderRadius: BorderRadius.circular(DS.r10),
        border: Border.all(
          color: c.isActive ? DS.border : DS.rose.withOpacity(0.3),
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: c.isActive ? DS.indigo.withOpacity(0.2) : DS.rose.withOpacity(0.2),
            child: Text(
              c.name.isNotEmpty ? c.name[0].toUpperCase() : 'C',
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: c.isActive ? DS.indigo : DS.rose,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        c.name,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: DS.textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: DS.indigo.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        c.code.toUpperCase(),
                        style: GoogleFonts.inter(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: DS.indigo,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  '${c.totalUsers} users  ·  ${c.totalDepartments} departments  ·  ${c.totalDocuments} docs',
                  style: DS.caption,
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: c.isActive ? DS.emerald.withOpacity(0.15) : DS.rose.withOpacity(0.15),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: c.isActive ? DS.emerald.withOpacity(0.3) : DS.rose.withOpacity(0.3),
              ),
            ),
            child: Text(
              c.isActive ? 'Active' : 'Suspended',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: c.isActive ? DS.emerald : DS.rose,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
