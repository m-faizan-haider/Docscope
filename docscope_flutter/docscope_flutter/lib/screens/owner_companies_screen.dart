import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/api_service.dart';
import '../models/models.dart';
import '../widgets/theme.dart';
import '../widgets/document_viewer_dialog.dart';

class OwnerCompaniesScreen extends StatefulWidget {
  const OwnerCompaniesScreen({super.key});

  @override
  State<OwnerCompaniesScreen> createState() => _OwnerCompaniesScreenState();
}

class _OwnerCompaniesScreenState extends State<OwnerCompaniesScreen> {
  List<CompanyTenant> _companies = [];
  bool _loading = true;
  String? _error;
  String _search = '';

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
      _companies = await ApiService.getOwnerCompanies();
    } catch (e) {
      _error = friendlyErrorMessage(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _toggleStatus(CompanyTenant company) async {
    final action = company.isActive ? 'Suspend' : 'Activate';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: DS.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DS.r16),
          side: const BorderSide(color: DS.border),
        ),
        title: Text(
          '$action Company: ${company.name}',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: company.isActive ? DS.rose : DS.emerald,
          ),
        ),
        content: Text(
          company.isActive
              ? 'Warning: Suspending this company will immediately lock out all its administrators and employees from logging in or issuing RAG queries. Continue?'
              : 'Reactivating this company will restore full platform access for its administrators and staff. Continue?',
          style: DS.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: DS.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: company.isActive ? DS.rose : DS.emerald,
            ),
            child: Text(action, style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final res = await ApiService.toggleCompanyStatus(company.companyId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message'] ?? 'Company status updated'),
          backgroundColor: DS.emerald,
        ),
      );
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyErrorMessage(e)),
          backgroundColor: DS.rose,
        ),
      );
    }
  }

  void _showOnboardDialog() {
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final domainCtrl = TextEditingController();
    final adminUserCtrl = TextEditingController();
    final adminPassCtrl = TextEditingController();
    String selectedPlan = 'Business';
    bool submitting = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: DS.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DS.r16),
            side: const BorderSide(color: DS.indigo, width: 1.5),
          ),
          title: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: DS.primarySolid,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.add_business_rounded, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Onboard New Company',
                      style: GoogleFonts.inter(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: DS.textPrimary,
                      ),
                    ),
                    Text(
                      'Provision company tenant & primary administrator',
                      style: DS.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Company Name
                  Text('Company Name *', style: DS.caption),
                  const SizedBox(height: 6),
                  TextField(
                    controller: nameCtrl,
                    onChanged: (val) {
                      if (codeCtrl.text.isEmpty) {
                        setDialogState(() {
                          codeCtrl.text = val.trim().toLowerCase().replaceAll(' ', '_');
                        });
                      }
                    },
                    decoration: const InputDecoration(
                      hintText: 'e.g. Zenith Global Logistics',
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Company Code & Plan
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Tenant Code *', style: DS.caption),
                            const SizedBox(height: 6),
                            TextField(
                              controller: codeCtrl,
                              decoration: const InputDecoration(
                                hintText: 'e.g. zenith_global',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Plan Tier', style: DS.caption),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              value: selectedPlan,
                              dropdownColor: DS.card,
                              items: ['Starter', 'Business', 'Enterprise']
                                  .map((p) => DropdownMenuItem(
                                        value: p,
                                        child: Text(p, style: DS.body),
                                      ))
                                  .toList(),
                              onChanged: (v) => setDialogState(() => selectedPlan = v!),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Domain (optional)
                  Text('Corporate Domain (optional)', style: DS.caption),
                  const SizedBox(height: 6),
                  TextField(
                    controller: domainCtrl,
                    decoration: const InputDecoration(
                      hintText: 'e.g. zenithlogistics.com',
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Primary Admin
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: DS.surface,
                      borderRadius: BorderRadius.circular(DS.r10),
                      border: Border.all(color: DS.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.admin_panel_settings_outlined,
                                color: DS.indigo, size: 18),
                            const SizedBox(width: 6),
                            Text(
                              'Company Administrator Credentials',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: DS.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: adminUserCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Admin Username *',
                            hintText: 'e.g. zenith_admin',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: adminPassCtrl,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'Admin Password *',
                            hintText: 'Minimum 6 characters',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel', style: TextStyle(color: DS.textSecondary)),
            ),
            ElevatedButton(
              onPressed: submitting
                  ? null
                  : () async {
                      final name = nameCtrl.text.trim();
                      final code = codeCtrl.text.trim();
                      final adminUser = adminUserCtrl.text.trim();
                      final adminPass = adminPassCtrl.text.trim();

                      if (name.isEmpty || code.isEmpty || adminUser.isEmpty || adminPass.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Please fill in all required fields'),
                            backgroundColor: DS.rose,
                          ),
                        );
                        return;
                      }

                      final messenger = ScaffoldMessenger.of(context);
                      final nav = Navigator.of(ctx);

                      setDialogState(() => submitting = true);
                      try {
                        await ApiService.createCompany(
                          name: name,
                          code: code,
                          domain: domainCtrl.text.trim().isEmpty ? null : domainCtrl.text.trim(),
                          planTier: selectedPlan,
                          adminUsername: adminUser,
                          adminPassword: adminPass,
                          initialDepartments: ['Operations', 'Finance', 'HR', 'Legal'],
                        );
                        nav.pop();
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text("Company '$name' successfully onboarded!"),
                            backgroundColor: DS.emerald,
                          ),
                        );
                        _load();
                      } catch (e) {
                        setDialogState(() => submitting = false);
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(friendlyErrorMessage(e)),
                            backgroundColor: DS.rose,
                          ),
                        );
                      }
                    },
              child: submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Create & Provision'),
            ),
          ],
        ),
      ),
    );
  }

  void _showDrillDownModal(CompanyTenant c) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => _CompanyDrillDownDialog(company: c),
    );
  }


  @override
  Widget build(BuildContext context) {
    final filtered = _companies.where((c) {
      if (_search.isEmpty) return true;
      final q = _search.toLowerCase();
      return c.name.toLowerCase().contains(q) ||
          c.code.toLowerCase().contains(q) ||
          (c.domain != null && c.domain!.toLowerCase().contains(q));
    }).toList();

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
              title: 'Client Company Tenants',
              subtitle:
                  'Multi-tenant directory, isolated vector vaults, and master billing kill-switch',
              action: ElevatedButton.icon(
                onPressed: _showOnboardDialog,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Onboard New Company'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: DS.indigo,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                ),
              ),
            ),
            const SizedBox(height: DS.s24),

            // Search Bar & Filter Stats
            LayoutBuilder(builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 620;
              final searchField = Container(
                decoration: BoxDecoration(
                  color: DS.surface,
                  borderRadius: BorderRadius.circular(DS.r12),
                  border: Border.all(color: DS.border),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: TextField(
                  onChanged: (v) => setState(() => _search = v),
                  style: DS.body,
                  decoration: const InputDecoration(
                    filled: false,
                    icon: Icon(Icons.search_rounded, color: DS.textSecondary),
                    hintText: 'Search companies by name, code, domain...',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              );

              final countBadge = Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: DS.surface,
                  borderRadius: BorderRadius.circular(DS.r12),
                  border: Border.all(color: DS.border),
                ),
                child: Text(
                  '${_companies.length} Companies Total',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: DS.textPrimary,
                  ),
                ),
              );

              if (isNarrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    searchField,
                    const SizedBox(height: 10),
                    Align(alignment: Alignment.centerLeft, child: countBadge),
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: searchField),
                  const SizedBox(width: 12),
                  countBadge,
                ],
              );
            }),
            const SizedBox(height: DS.s20),

            if (_loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(48.0),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_error != null)
              ErrorRetryCard(message: _error!, onRetry: _load)
            else if (filtered.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(48.0),
                  child: Column(
                    children: [
                      const Icon(Icons.domain_disabled_rounded,
                          color: DS.textSecondary, size: 48),
                      const SizedBox(height: 12),
                      Text('No matching companies found', style: DS.heading3),
                      const SizedBox(height: 4),
                      Text('Try adjusting your search criteria', style: DS.caption),
                    ],
                  ),
                ),
              )
            else
              _buildCompanyGrid(filtered),
          ],
        ),
      ),
    );
  }

  Widget _buildCompanyGrid(List<CompanyTenant> companies) {
    return LayoutBuilder(builder: (context, constraints) {
      final isWide = constraints.maxWidth > 950;
      final isMobile = constraints.maxWidth < 650;
      final crossAxisCount = isWide ? 2 : 1;

      if (isMobile) {
        return ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: companies.length,
          separatorBuilder: (_, __) => const SizedBox(height: 14),
          itemBuilder: (context, i) => _buildCompanyCard(companies[i], isMobile: true),
        );
      }

      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          mainAxisExtent: 240,
        ),
        itemCount: companies.length,
        itemBuilder: (context, i) => _buildCompanyCard(companies[i], isMobile: false),
      );
    });
  }

  Widget _buildCompanyCard(CompanyTenant c, {bool isMobile = false}) {
    return SurfaceCard(
      accentColor: c.isActive ? null : DS.rose,
      showTopBorder: !c.isActive,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top bar: Avatar + Name + Badges
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: c.isActive ? DS.primarySolid : DS.rose,
                  borderRadius: BorderRadius.circular(DS.r12),
                ),
                child: Center(
                  child: Text(
                    c.name.isNotEmpty ? c.name[0].toUpperCase() : 'C',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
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
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: DS.textPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: DS.indigo.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            c.code.toUpperCase(),
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: DS.indigo,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      c.domain ?? 'No custom domain bound',
                      style: DS.caption,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              // Plan & Status
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: DS.amber.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: DS.amber.withOpacity(0.4)),
                    ),
                    child: Text(
                      c.planTier.toUpperCase(),
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: DS.amber,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: c.isActive ? DS.emerald.withOpacity(0.15) : DS.rose.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: c.isActive ? DS.emerald.withOpacity(0.4) : DS.rose.withOpacity(0.4),
                      ),
                    ),
                    child: Text(
                      c.isActive ? 'Active' : 'Suspended',
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: c.isActive ? DS.emerald : DS.rose,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const Spacer(),

          // Metrics row: Users, Departments, Documents
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: DS.surface,
              borderRadius: BorderRadius.circular(DS.r10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildMetric(Icons.people_outline_rounded, '${c.totalUsers}', c.totalUsers == 1 ? 'User' : 'Users'),
                _buildMetric(Icons.apartment_rounded, '${c.totalDepartments}', c.totalDepartments == 1 ? 'Dept' : 'Depts'),
                _buildMetric(Icons.description_outlined, '${c.totalDocuments}', c.totalDocuments == 1 ? 'Doc' : 'Docs'),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Actions: Drill Down Button & Master Suspend Switch
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _showDrillDownModal(c),
                  icon: const Icon(Icons.remove_red_eye_outlined, size: 16),
                  label: Text(isMobile ? 'Drill Down' : 'Drill Down & View Data'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: DS.cyan,
                    side: BorderSide(color: DS.cyan.withOpacity(0.4)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => _toggleStatus(c),
                icon: Icon(
                  c.isActive ? Icons.lock_outline_rounded : Icons.lock_open_rounded,
                  size: 16,
                ),
                label: Text(c.isActive ? 'Suspend' : 'Activate'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.isActive ? DS.rose : DS.emerald,
                  side: BorderSide(
                    color: (c.isActive ? DS.rose : DS.emerald).withOpacity(0.4),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetric(IconData icon, String value, String label) {
    return Row(
      children: [
        Icon(icon, color: DS.textSecondary, size: 16),
        const SizedBox(width: 6),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: DS.textPrimary,
          ),
        ),
        const SizedBox(width: 4),
        Text(label, style: DS.caption),
      ],
    );
  }
}

// ─── Company Drill Down Bottom Sheet / Modal ───

class _CompanyDrillDownDialog extends StatefulWidget {
  final CompanyTenant company;
  const _CompanyDrillDownDialog({required this.company});

  @override
  State<_CompanyDrillDownDialog> createState() => _CompanyDrillDownDialogState();
}

class _CompanyDrillDownDialogState extends State<_CompanyDrillDownDialog>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _details;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    _loadDetails();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadDetails() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _details = await ApiService.getCompanyDetails(widget.company.companyId);
    } catch (e) {
      _error = friendlyErrorMessage(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.company;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: Container(
        width: 900,
        height: 640,
        decoration: BoxDecoration(
          color: DS.surface,
          borderRadius: BorderRadius.circular(DS.r16),
          border: Border.all(color: DS.indigo.withOpacity(0.4), width: 1.5),
          boxShadow: DS.cardElevation,
        ),
        child: Material(
          color: Colors.transparent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: DS.border)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: c.isActive ? DS.primarySolid : DS.rose,
                        borderRadius: BorderRadius.circular(DS.r12),
                      ),
                      child: Center(
                        child: Text(
                          c.name.isNotEmpty ? c.name[0].toUpperCase() : 'C',
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                c.name,
                                style: GoogleFonts.inter(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: DS.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: DS.indigo.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  c.code.toUpperCase(),
                                  style: GoogleFonts.inter(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: DS.indigo,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: DS.amber.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  c.planTier.toUpperCase(),
                                  style: GoogleFonts.inter(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: DS.amber,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Corporate Domain: ${c.domain ?? "Not configured"}  ·  Status: ${c.isActive ? "Active" : "Suspended"}',
                            style: DS.caption,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded, color: DS.textSecondary),
                      tooltip: 'Close',
                    ),
                  ],
                ),
              ),

              // TabBar
              Container(
                decoration: const BoxDecoration(
                  color: DS.card,
                  border: Border(bottom: BorderSide(color: DS.border)),
                ),
                child: TabBar(
                  controller: _tabCtrl,
                  indicatorColor: DS.cyan,
                  indicatorWeight: 3,
                  labelColor: DS.textPrimary,
                  unselectedLabelColor: DS.textSecondary,
                  tabs: [
                    Tab(
                      icon: const Icon(Icons.people_alt_outlined, size: 18),
                      text: 'Users & Staff (${_details?['users']?.length ?? 0})',
                    ),
                    Tab(
                      icon: const Icon(Icons.apartment_outlined, size: 18),
                      text: 'Departments (${_details?['departments']?.length ?? 0})',
                    ),
                    Tab(
                      icon: const Icon(Icons.folder_outlined, size: 18),
                      text: 'Knowledge Vault (${_details?['documents']?.length ?? 0})',
                    ),
                  ],
                ),
              ),

              // Content
              Expanded(
                child: _loading
                    ? const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(),
                            SizedBox(height: 16),
                            Text(
                              'Loading tenant intelligence...',
                              style: TextStyle(color: DS.textSecondary),
                            ),
                          ],
                        ),
                      )
                    : _error != null
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.error_outline_rounded, color: DS.rose, size: 36),
                                const SizedBox(height: 8),
                                Text(_error!, style: const TextStyle(color: DS.rose)),
                                const SizedBox(height: 12),
                                ElevatedButton(onPressed: _loadDetails, child: const Text('Retry')),
                              ],
                            ),
                          )
                        : TabBarView(
                            controller: _tabCtrl,
                            children: [
                              _buildUsersTab(),
                              _buildDepartmentsTab(),
                              _buildDocumentsTab(),
                            ],
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUsersTab() {
    final List users = _details?['users'] ?? [];
    if (users.isEmpty) {
      return Center(child: Text('No users found in this company.', style: DS.caption));
    }

    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: users.length,
      separatorBuilder: (_, __) => const Divider(color: DS.border),
      itemBuilder: (context, i) {
        final u = users[i];
        final bool isActive = u['is_active'] ?? true;
        final String role = (u['role'] ?? 'employee').toString().toUpperCase();

        return Material(
          color: Colors.transparent,
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: role == 'ADMIN'
                  ? DS.indigo.withOpacity(0.2)
                  : DS.cyan.withOpacity(0.2),
              child: Icon(
                role == 'ADMIN' ? Icons.admin_panel_settings_rounded : Icons.person_rounded,
                color: role == 'ADMIN' ? DS.indigo : DS.cyan,
                size: 20,
              ),
            ),
            title: Row(
              children: [
                Text(
                  u['username'] ?? '',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: DS.textPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: role == 'ADMIN'
                        ? DS.indigo.withOpacity(0.15)
                        : DS.cyan.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    role,
                    style: GoogleFonts.inter(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: role == 'ADMIN' ? DS.indigo : DS.cyan,
                    ),
                  ),
                ),
              ],
            ),
            subtitle: Text(
              'Dept: ${u['department_name']}  ·  Created: ${u['created_at'] != null ? u['created_at'].toString().split('T').first : "N/A"}',
              style: DS.caption,
            ),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: isActive ? DS.emerald.withOpacity(0.15) : DS.rose.withOpacity(0.15),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                isActive ? 'Active' : 'Inactive',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: isActive ? DS.emerald : DS.rose,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDepartmentsTab() {
    final List depts = _details?['departments'] ?? [];
    if (depts.isEmpty) {
      return Center(child: Text('No departments initialized.', style: DS.caption));
    }

    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: depts.length,
      separatorBuilder: (_, __) => const Divider(color: DS.border),
      itemBuilder: (context, i) {
        final d = depts[i];
        return Material(
          color: Colors.transparent,
          child: ListTile(
            leading: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: DS.violet.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.apartment_rounded, color: DS.violet, size: 20),
            ),
            title: Text(
              d['dept_name'] ?? '',
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: DS.textPrimary,
              ),
            ),
            subtitle: Text(
              'Vector Collection: ${d['collection_name']}',
              style: DS.caption,
            ),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: DS.surface,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: DS.border),
              ),
              child: Text(
                '${d['document_count']} docs',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: DS.violet,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDocumentsTab() {
    final List docs = _details?['documents'] ?? [];
    if (docs.isEmpty) {
      return Center(
        child: Text('No documents uploaded in this company yet.', style: DS.caption),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: docs.length,
      separatorBuilder: (_, __) => const Divider(color: DS.border),
      itemBuilder: (context, i) {
        final doc = docs[i];
        return Material(
          color: Colors.transparent,
          child: ListTile(
            onTap: () {
              final docId = doc['doc_id'] as int?;
              if (docId != null) {
                showDialog(
                  context: context,
                  builder: (_) => DocumentViewerDialog(
                    docId: docId,
                    initialFilename: doc['filename'],
                    initialDepartment: doc['department_name'],
                  ),
                );
              }
            },
            leading: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: DS.indigo.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.description_rounded, color: DS.indigo, size: 20),
            ),
            title: Text(
              doc['filename'] ?? '',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: DS.textPrimary,
              ),
            ),
            subtitle: Text(
              'Dept: ${doc['department_name']}  ·  Chunks: ${doc['chunk_count']}  ·  Uploaded: ${doc['uploaded_at'] != null ? doc['uploaded_at'].toString().split('T').first : "N/A"}',
              style: DS.caption,
            ),
            trailing: const Icon(Icons.open_in_new_rounded, size: 16, color: DS.indigo),
          ),
        );
      },
    );
  }
}
