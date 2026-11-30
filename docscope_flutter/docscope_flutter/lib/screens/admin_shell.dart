import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/change_password_dialog.dart';
import '../widgets/theme.dart';
import 'admin_dashboard_screen.dart';
import 'admin_users_screen.dart';
import 'admin_documents_screen.dart';
import 'admin_alerts_screen.dart';
import 'admin_audit_screen.dart';
import 'query_screen.dart';
import 'history_screen.dart';

class AdminShell extends StatefulWidget {
  final VoidCallback onLogout;
  const AdminShell({super.key, required this.onLogout});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> with SingleTickerProviderStateMixin {
  int _selectedIndex = 0;
  late AnimationController _fadeCtrl;
  late Animation<double> _fadeAnim;

  static const _navItems = [
    (Icons.dashboard_rounded,    Icons.dashboard_outlined,    'Dashboard',  'Overview'),
    (Icons.people_rounded,       Icons.people_outline,        'Users',      'Manage users'),
    (Icons.folder_rounded,       Icons.folder_outlined,       'Documents',  'Knowledge base'),
    (Icons.chat_bubble_rounded,  Icons.chat_bubble_outline,   'Query',      'Ask documents'),
    (Icons.history_rounded,      Icons.history,               'History',    'Query logs'),
    (Icons.warning_rounded,      Icons.warning_amber_outlined,'Alerts',     'Security events'),
    (Icons.receipt_long_rounded, Icons.receipt_long_outlined, 'Audit',      'Full audit trail'),
  ];

  final _screens = const [
    AdminDashboardScreen(),
    AdminUsersScreen(),
    AdminDocumentsScreen(),
    QueryScreen(),
    HistoryScreen(),
    AdminAlertsScreen(),
    AdminAuditScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 220));
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _fadeCtrl.value = 1.0;
  }

  @override
  void dispose() { _fadeCtrl.dispose(); super.dispose(); }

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
                    child: const Icon(Icons.shield_rounded, color: Colors.white, size: 16),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'DocScope Admin',
                    style: DS.sans(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              actions: [
                PopupMenuButton<int>(
                  icon: const Icon(Icons.more_vert_rounded, color: DS.textSecondary),
                  color: DS.surface,
                  onSelected: _navigate,
                  itemBuilder: (ctx) => [
                    const PopupMenuItem(value: 0, child: Text('Dashboard')),
                    const PopupMenuItem(value: 1, child: Text('Users')),
                    const PopupMenuItem(value: 2, child: Text('Documents')),
                    const PopupMenuItem(value: 3, child: Text('Query RAG')),
                    const PopupMenuItem(value: 4, child: Text('History')),
                    const PopupMenuItem(value: 5, child: Text('Security Alerts')),
                    const PopupMenuItem(value: 6, child: Text('Audit Trail')),
                  ],
                ),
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
            : Row(children: [
                _buildSidebar(isWide),
                Expanded(
                  child: FadeTransition(
                    opacity: _fadeAnim,
                    child: _screens[_selectedIndex],
                  ),
                ),
              ]),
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
                currentIndex: _selectedIndex > 4 ? 4 : _selectedIndex,
                onTap: (i) => _navigate(i),
                backgroundColor: DS.surface,
                selectedItemColor: DS.indigo,
                unselectedItemColor: DS.textSecondary,
                selectedFontSize: 11,
                unselectedFontSize: 10,
                type: BottomNavigationBarType.fixed,
                items: const [
                  BottomNavigationBarItem(
                    icon: Icon(Icons.dashboard_outlined),
                    activeIcon: Icon(Icons.dashboard_rounded),
                    label: 'Home',
                  ),
                  BottomNavigationBarItem(
                    icon: Icon(Icons.people_outline_rounded),
                    activeIcon: Icon(Icons.people_rounded),
                    label: 'Users',
                  ),
                  BottomNavigationBarItem(
                    icon: Icon(Icons.folder_outlined),
                    activeIcon: Icon(Icons.folder_rounded),
                    label: 'Vault',
                  ),
                  BottomNavigationBarItem(
                    icon: Icon(Icons.chat_bubble_outline),
                    activeIcon: Icon(Icons.chat_bubble_rounded),
                    label: 'Query',
                  ),
                  BottomNavigationBarItem(
                    icon: Icon(Icons.receipt_long_outlined),
                    activeIcon: Icon(Icons.receipt_long_rounded),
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
      width: wide ? 240 : 72,
      decoration: const BoxDecoration(
        color: DS.surface,
        border: Border(right: BorderSide(color: DS.border)),
      ),
      child: Column(children: [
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
              ? Row(children: [
                  Container(
                    width: 36, height: 36,
                    decoration: BoxDecoration(
                      color: DS.primarySolid,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.shield_outlined, color: Colors.white, size: 18),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        ApiService.companyName.isNotEmpty
                            ? ApiService.companyName
                            : 'DocScope Sovereign',
                        style: DS.sans(
                          fontSize: 15, fontWeight: FontWeight.w700, color: DS.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'Sovereign AI Knowledge Vault • Admin',
                        style: DS.sans(
                          fontSize: 12, color: DS.textMuted, fontWeight: FontWeight.w400,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ]),
                  ),
                ])
              : Center(child: Container(
                  width: 36, height: 36,
                  decoration: BoxDecoration(
                    color: DS.primarySolid,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.shield_outlined, color: Colors.white, size: 18),
                )),
        ),

        // User info chip
        if (wide)
          Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: DS.card,
              border: Border.all(color: DS.border),
              borderRadius: BorderRadius.circular(DS.r12),
            ),
            child: Row(children: [
              Container(
                width: 30, height: 30,
                decoration: BoxDecoration(
                  color: DS.primarySolid,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(child: Text(
                  (ApiService.username.isNotEmpty ? ApiService.username[0] : 'A').toUpperCase(),
                  style: DS.sans(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white),
                )),
              ),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ApiService.username.isNotEmpty ? ApiService.username : 'Admin', style: DS.sans(
                  fontSize: 13, fontWeight: FontWeight.w600, color: DS.textPrimary,
                ), overflow: TextOverflow.ellipsis),
                Text('Administrator', style: DS.sans(
                  fontSize: 12, color: DS.textMuted,
                )),
              ])),
            ]),
          ),

        const SizedBox(height: 8),

        // Nav items
        Expanded(
          child: ListView.builder(
            padding: EdgeInsets.zero,
            itemCount: _navItems.length,
            itemBuilder: (_, i) {
              final item = _navItems[i];
              if (wide) {
                return SidebarItem(
                  icon: _selectedIndex == i ? item.$1 : item.$2,
                  label: item.$3,
                  selected: _selectedIndex == i,
                  onTap: () => _navigate(i),
                  badgeColor: i == 5 ? DS.rose : null, // alerts badge
                );
              } else {
                return Tooltip(
                  message: item.$3,
                  preferBelow: false,
                  child: InkWell(
                    onTap: () => _navigate(i),
                    child: Container(
                      height: 56,
                      alignment: Alignment.center,
                      child: Icon(
                        _selectedIndex == i ? item.$1 : item.$2,
                        size: 20,
                        color: _selectedIndex == i ? DS.indigo : DS.textSecondary,
                      ),
                    ),
                  ),
                );
              }
            },
          ),
        ),

        // Bottom section
        Container(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: DS.border)),
          ),
          child: wide
              ? Column(children: [
                  const SizedBox(height: 8),
                  _sidebarFooterItem(Icons.help_outline, 'Documentation', () {}),
                  _sidebarFooterItem(Icons.lock_reset, 'Change Password', () {
                    showChangePasswordDialog(context);
                  }),
                  _sidebarFooterItem(Icons.logout, 'Sign Out', () async {
                    await ApiService.logout();
                    widget.onLogout();
                  }, color: DS.rose),
                  const SizedBox(height: 8),
                ])
              : Column(children: [
                  _iconButton(Icons.lock_reset, DS.textSecondary, () {
                    showChangePasswordDialog(context);
                  }),
                  _iconButton(Icons.logout, DS.rose, () async {
                    await ApiService.logout();
                    widget.onLogout();
                  }),
                  const SizedBox(height: 8),
                ]),
        ),
      ]),
    );
  }

  Widget _sidebarFooterItem(IconData icon, String label, VoidCallback onTap, {Color? color}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(DS.r12),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(children: [
          Icon(icon, size: 16, color: color ?? DS.textSecondary),
          const SizedBox(width: 12),
          Text(label, style: DS.sans(
            fontSize: 13, color: color ?? DS.textSecondary,
          )),
        ]),
      ),
    );
  }

  Widget _iconButton(IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 56, width: double.infinity,
        child: Icon(icon, size: 18, color: color),
      ),
    );
  }
}
