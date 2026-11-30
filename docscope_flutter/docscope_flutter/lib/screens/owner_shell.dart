import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/change_password_dialog.dart';
import '../widgets/theme.dart';
import 'owner_dashboard_screen.dart';
import 'owner_companies_screen.dart';
import 'owner_requests_screen.dart';
import 'admin_alerts_screen.dart';
import 'admin_audit_screen.dart';

class OwnerShell extends StatefulWidget {
  final VoidCallback onLogout;
  const OwnerShell({super.key, required this.onLogout});

  @override
  State<OwnerShell> createState() => _OwnerShellState();
}

class _OwnerShellState extends State<OwnerShell> with SingleTickerProviderStateMixin {
  int _selectedIndex = 0;
  late AnimationController _fadeCtrl;
  late Animation<double> _fadeAnim;

  static const _navItems = [
    (Icons.analytics_rounded,       Icons.analytics_outlined,      'Overview',   'Global telemetry'),
    (Icons.apartment_rounded,       Icons.apartment_outlined,      'Companies',  'Tenants & vaults'),
    (Icons.pending_actions_rounded, Icons.pending_actions_outlined, 'Requests',  'Onboarding queue'),
    (Icons.security_rounded,        Icons.shield_outlined,         'Security',   'Global alerts'),
    (Icons.receipt_long_rounded,    Icons.receipt_long_outlined,   'Audit',      'Master audit trail'),
  ];

  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 220));
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _fadeCtrl.value = 1.0;

    _screens = [
      OwnerDashboardScreen(onNavigateTab: _navigate),
      const OwnerCompaniesScreen(),
      const OwnerRequestsScreen(),
      const AdminAlertsScreen(),
      const AdminAuditScreen(),
    ];
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    super.dispose();
  }

  void _navigate(int index) async {
    if (index == _selectedIndex) return;
    await _fadeCtrl.reverse();
    setState(() => _selectedIndex = index);
    _fadeCtrl.forward();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 700;
    final isWide = width > 900;

    return Scaffold(
      backgroundColor: DS.bg,
      appBar: isMobile
          ? AppBar(
              backgroundColor: DS.surface,
              elevation: 0,
              title: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: DS.primarySolid,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(Icons.hub_rounded, color: Colors.white, size: 16),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'DocScope Owner',
                    style: DS.sans(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.logout_rounded, color: DS.rose, size: 20),
                  onPressed: () async {
                    await ApiService.logout();
                    widget.onLogout();
                  },
                ),
              ],
            )
          : null,
      body: SafeArea(
        child: isMobile
            ? FadeTransition(
                opacity: _fadeAnim,
                child: _screens[_selectedIndex],
              )
            : Row(
                children: [
                  _buildSidebar(isWide),
                  Expanded(
                    child: FadeTransition(
                      opacity: _fadeAnim,
                      child: _screens[_selectedIndex],
                    ),
                  ),
                ],
              ),
      ),
      bottomNavigationBar: isMobile
          ? SafeArea(
              top: false,
              child: Container(
                decoration: const BoxDecoration(
                  color: DS.surface,
                  border: Border(top: BorderSide(color: DS.border)),
                ),
                child: BottomNavigationBar(
                currentIndex: _selectedIndex,
                onTap: _navigate,
                backgroundColor: DS.surface,
                selectedItemColor: DS.cyan,
                unselectedItemColor: DS.textSecondary,
                selectedFontSize: 11,
                unselectedFontSize: 10,
                type: BottomNavigationBarType.fixed,
                items: const [
                  BottomNavigationBarItem(
                    icon: Icon(Icons.analytics_outlined),
                    activeIcon: Icon(Icons.analytics),
                    label: 'Overview',
                  ),
                  BottomNavigationBarItem(
                    icon: Icon(Icons.business_outlined),
                    activeIcon: Icon(Icons.business),
                    label: 'Tenants',
                  ),
                  BottomNavigationBarItem(
                    icon: Icon(Icons.assignment_outlined),
                    activeIcon: Icon(Icons.assignment),
                    label: 'Requests',
                  ),
                  BottomNavigationBarItem(
                    icon: Icon(Icons.security_outlined),
                    activeIcon: Icon(Icons.security),
                    label: 'Red Team',
                  ),
                  BottomNavigationBarItem(
                    icon: Icon(Icons.receipt_long_outlined),
                    activeIcon: Icon(Icons.receipt_long),
                    label: 'Audit',
                  ),
                ],
              ),
            ),
          )
          : null,
    );
  }

  Widget _buildSidebar(bool wide) {
    return Container(
      width: wide ? 250 : 72,
      decoration: const BoxDecoration(
        color: DS.surface,
        border: Border(right: BorderSide(color: DS.border)),
      ),
      child: Column(
        children: [
          // Brand
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: wide ? 20 : 0,
              vertical: 24,
            ),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: DS.border)),
            ),
            child: wide
                ? Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: DS.primarySolid,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.hub_rounded, color: Colors.white, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'DocScope',
                                  style: DS.sans(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: DS.textPrimary,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: DS.amber.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    'PRO',
                                    style: DS.sans(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: DS.amber,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              'Platform Master Portal',
                              style: DS.sans(
                                fontSize: 11,
                                color: DS.textMuted,
                                fontWeight: FontWeight.w400,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : Center(
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: DS.primarySolid,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.hub_rounded, color: Colors.white, size: 20),
                    ),
                  ),
          ),

          // Platform Owner Profile chip
          if (wide)
            Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: DS.card,
                border: Border.all(color: DS.border),
                borderRadius: BorderRadius.circular(DS.r12),
              ),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: DS.primarySolid,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(
                      child: Text(
                        (ApiService.username.isNotEmpty ? ApiService.username[0] : 'F').toUpperCase(),
                        style: DS.sans(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ApiService.username.isNotEmpty ? ApiService.username : 'Faizan',
                          style: DS.sans(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: DS.textPrimary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'Platform Owner (God-Mode)',
                          style: DS.sans(
                            fontSize: 10,
                            color: DS.amber,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 8),

          // Nav items
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              itemCount: _navItems.length,
              itemBuilder: (context, i) {
                final (iconActive, iconIdle, label, desc) = _navItems[i];
                final active = i == _selectedIndex;

                return InkWell(
                  onTap: () => _navigate(i),
                  borderRadius: BorderRadius.circular(DS.r10),
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 3),
                    padding: EdgeInsets.symmetric(
                      horizontal: wide ? 14 : 0,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: active ? DS.hover : Colors.transparent,
                      borderRadius: BorderRadius.circular(DS.r10),
                      border: Border.all(
                        color: Colors.transparent,
                      ),
                    ),
                    child: wide
                        ? Row(
                            children: [
                              Icon(
                                active ? iconActive : iconIdle,
                                color: active ? DS.primary : DS.textSecondary,
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      label,
                                      style: DS.sans(
                                        fontSize: 13,
                                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                                        color: active ? DS.textPrimary : DS.textSecondary,
                                      ),
                                    ),
                                    Text(
                                      desc,
                                      style: DS.sans(
                                        fontSize: 10,
                                        color: active
                                            ? DS.textSecondary
                                            : DS.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (active)
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: Colors.transparent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          )
                        : Center(
                            child: Icon(
                              active ? iconActive : iconIdle,
                              color: active ? DS.primary : DS.textSecondary,
                              size: 22,
                            ),
                          ),
                  ),
                );
              },
            ),
          ),

          // Change Password + Sign Out buttons
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: DS.border)),
            ),
            child: Column(
              children: [
                InkWell(
                  onTap: () => showChangePasswordDialog(context),
                  borderRadius: BorderRadius.circular(DS.r10),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: wide ? 14 : 0,
                      vertical: 10,
                    ),
                    child: wide
                        ? Row(
                            children: [
                              const Icon(Icons.lock_reset_rounded, color: DS.textSecondary, size: 20),
                              const SizedBox(width: 12),
                              Text(
                                'Change Password',
                                style: DS.sans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: DS.textSecondary,
                                ),
                              ),
                            ],
                          )
                        : const Center(
                            child: Icon(Icons.lock_reset_rounded, color: DS.textSecondary, size: 22),
                          ),
                  ),
                ),
                InkWell(
                  onTap: () async {
                    await ApiService.logout();
                    widget.onLogout();
                  },
                  borderRadius: BorderRadius.circular(DS.r10),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: wide ? 14 : 0,
                      vertical: 12,
                    ),
                    child: wide
                        ? Row(
                            children: [
                              const Icon(Icons.logout_rounded, color: DS.rose, size: 20),
                              const SizedBox(width: 12),
                              Text(
                                'Sign Out',
                                style: DS.sans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: DS.rose,
                                ),
                              ),
                            ],
                          )
                        : const Center(
                            child: Icon(Icons.logout_rounded, color: DS.rose, size: 22),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
