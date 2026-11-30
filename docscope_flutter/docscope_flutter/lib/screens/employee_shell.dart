import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/change_password_dialog.dart';
import '../widgets/theme.dart';
import 'query_screen.dart';
import 'history_screen.dart';

class EmployeeShell extends StatefulWidget {
  final VoidCallback onLogout;
  const EmployeeShell({super.key, required this.onLogout});

  @override
  State<EmployeeShell> createState() => _EmployeeShellState();
}

class _EmployeeShellState extends State<EmployeeShell>
    with SingleTickerProviderStateMixin {
  int _selectedIndex = 0;
  late AnimationController _fadeCtrl;
  late Animation<double> _fadeAnim;

  final _screens = const [
    QueryScreen(),
    HistoryScreen(),
  ];

  static const _navItems = [
    (Icons.chat_bubble_rounded, Icons.chat_bubble_outline, 'Query'),
    (Icons.history_rounded,     Icons.history,             'History'),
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

  void _navigate(int i) async {
    if (i == _selectedIndex) return;
    await _fadeCtrl.reverse();
    setState(() => _selectedIndex = i);
    _fadeCtrl.forward();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 700;
    final isWide = width > 900;

    if (isMobile) {
      return Scaffold(
        backgroundColor: DS.bg,
        appBar: AppBar(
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
                child: const Icon(Icons.shield_outlined, color: Colors.white, size: 16),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ApiService.companyName.isNotEmpty
                          ? ApiService.companyName
                          : 'DocScope Sovereign',
                      style: DS.sans(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      ApiService.department.isNotEmpty
                          ? '${ApiService.department} Enclave'
                          : 'Employee',
                      style: DS.sans(
                        fontSize: 10,
                        color: DS.cyan,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.logout_rounded, color: DS.rose, size: 20),
              tooltip: 'Sign Out',
              onPressed: () async {
                await ApiService.logout();
                widget.onLogout();
              },
            ),
          ],
        ),
        body: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnim,
            child: _screens[_selectedIndex],
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: BottomNavigationBar(
          backgroundColor: DS.surface,
          selectedItemColor: DS.indigo,
          unselectedItemColor: DS.textSecondary,
          selectedLabelStyle: DS.sans(fontSize: 11, fontWeight: FontWeight.w600),
          unselectedLabelStyle: DS.sans(fontSize: 11),
          currentIndex: _selectedIndex,
          type: BottomNavigationBarType.fixed,
          onTap: _navigate,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.chat_bubble_outline),
              activeIcon: Icon(Icons.chat_bubble_rounded),
              label: 'Query',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.history),
              activeIcon: Icon(Icons.history_rounded),
              label: 'History',
            ),
          ],
        ),
      ),
    );
    }

    return Scaffold(
      backgroundColor: DS.bg,
      body: Row(children: [
        // ── Sidebar ──
        Container(
          width: isWide ? 200 : 64,
          decoration: const BoxDecoration(
            color: DS.surface,
            border: Border(right: BorderSide(color: DS.border)),
          ),
          child: Column(children: [
            // Brand
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: isWide ? 16 : 0, vertical: 20,
              ),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: DS.border)),
              ),
              child: isWide
                  ? Row(children: [
                      Container(
                        width: 32, height: 32,
                        decoration: BoxDecoration(
                          color: DS.primarySolid,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.shield_outlined, color: Colors.white, size: 16),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(
                            ApiService.companyName.isNotEmpty
                                ? ApiService.companyName
                                : 'DocScope Sovereign',
                            style: DS.sans(
                              fontSize: 14, fontWeight: FontWeight.w700, color: DS.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            ApiService.department.isNotEmpty
                                ? '${ApiService.department} Vault'
                                : 'Knowledge Vault',
                            style: DS.sans(
                              fontSize: 10, color: DS.cyan, fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ]),
                      ),
                    ])
                  : Center(child: Container(
                      width: 32, height: 32,
                      decoration: BoxDecoration(
                        color: DS.primarySolid,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.shield_outlined, color: Colors.white, size: 16),
                    )),
            ),

            // User chip
            if (isWide)
              Container(
                margin: const EdgeInsets.all(10),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: DS.card,
              border: Border.all(color: DS.border),
                  borderRadius: BorderRadius.circular(DS.r12),
                ),
                child: Row(children: [
                  Container(
                    width: 26, height: 26,
                    decoration: BoxDecoration(
                      color: DS.primarySolid,
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Center(child: Text(
                      ApiService.username.isNotEmpty ? ApiService.username[0].toUpperCase() : 'U',
                      style: DS.sans(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
                    )),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(ApiService.username, style: DS.sans(
                      fontSize: 11, fontWeight: FontWeight.w600, color: DS.textPrimary,
                    ), overflow: TextOverflow.ellipsis),
                    Text('Employee', style: DS.sans(fontSize: 9, color: DS.textSecondary)),
                  ])),
                ]),
              ),

            const SizedBox(height: 8),

            // Nav
            ...List.generate(_navItems.length, (i) {
              final item = _navItems[i];
              return isWide
                  ? SidebarItem(
                      icon: _selectedIndex == i ? item.$1 : item.$2,
                      label: item.$3,
                      selected: _selectedIndex == i,
                      onTap: () => _navigate(i),
                    )
                  : Tooltip(
                      message: item.$3,
                      child: InkWell(
                        onTap: () => _navigate(i),
                        child: SizedBox(
                          height: 52, width: double.infinity,
                          child: Icon(
                            _selectedIndex == i ? item.$1 : item.$2,
                            size: 20,
                            color: _selectedIndex == i ? DS.indigo : DS.textSecondary,
                          ),
                        ),
                      ),
                    );
            }),

            const Spacer(),

            // Change Password + Logout
            Container(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: DS.border)),
              ),
              child: isWide
                  ? Column(children: [
                      InkWell(
                        onTap: () => showChangePasswordDialog(context),
                        borderRadius: BorderRadius.circular(DS.r12),
                        child: Container(
                          margin: const EdgeInsets.fromLTRB(10, 10, 10, 2),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          child: Row(children: [
                            const Icon(Icons.lock_reset, size: 16, color: DS.textSecondary),
                            const SizedBox(width: 10),
                            Text('Change Password', style: DS.sans(fontSize: 13, color: DS.textSecondary)),
                          ]),
                        ),
                      ),
                      InkWell(
                        onTap: () async {
                          await ApiService.logout();
                          widget.onLogout();
                        },
                        borderRadius: BorderRadius.circular(DS.r12),
                        child: Container(
                          margin: const EdgeInsets.fromLTRB(10, 2, 10, 10),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          child: Row(children: [
                            const Icon(Icons.logout, size: 16, color: DS.rose),
                            const SizedBox(width: 10),
                            Text('Sign Out', style: DS.sans(fontSize: 13, color: DS.rose)),
                          ]),
                        ),
                      ),
                    ])
                  : Column(children: [
                      InkWell(
                        onTap: () => showChangePasswordDialog(context),
                        child: const SizedBox(
                          height: 44, width: double.infinity,
                          child: Icon(Icons.lock_reset, size: 18, color: DS.textSecondary),
                        ),
                      ),
                      InkWell(
                        onTap: () async {
                          await ApiService.logout();
                          widget.onLogout();
                        },
                        child: const SizedBox(
                          height: 48, width: double.infinity,
                          child: Icon(Icons.logout, size: 18, color: DS.rose),
                        ),
                      ),
                    ]),
            ),
            const SizedBox(height: 8),
          ]),
        ),

        // ── Content ──
        Expanded(
          child: FadeTransition(
            opacity: _fadeAnim,
            child: _screens[_selectedIndex],
          ),
        ),
      ]),
    );
  }
}

