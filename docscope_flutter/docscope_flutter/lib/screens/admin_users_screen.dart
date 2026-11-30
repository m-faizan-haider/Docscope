import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/api_service.dart';
import '../models/models.dart';
import '../widgets/theme.dart';

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  List<AppUser> _users = [];
  List<Department> _departments = [];
  bool _loading = true;
  String? _error;
  String _searchQuery = '';
  String _selectedDeptFilter = 'All';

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
      _users = await ApiService.getUsers();
      _departments = await ApiService.getDepartments();
    } catch (e) {
      _error = friendlyErrorMessage(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  void _showCreateDialog() {
    final usernameCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    String role = 'employee';
    int? deptId = _departments.isNotEmpty ? _departments.first.deptId : null;

    showDialog(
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
                color: DS.primarySolid,
                borderRadius: BorderRadius.circular(DS.r8),
              ),
              child: const Icon(Icons.person_add, color: Colors.white, size: 16),
            ),
            const SizedBox(width: 12),
            Text('Create User', style: DS.heading3),
          ]),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 8),
                TextField(
                  controller: usernameCtrl,
                  style: DS.body,
                  decoration: const InputDecoration(
                    labelText: 'Username',
                    prefixIcon: Icon(Icons.person_outline, size: 18),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: passwordCtrl,
                  obscureText: true,
                  style: DS.body,
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    prefixIcon: Icon(Icons.lock_outline, size: 18),
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: role,
                  style: DS.body,
                  decoration: const InputDecoration(labelText: 'Role'),
                  dropdownColor: DS.surface,
                  items: const [
                    DropdownMenuItem(value: 'employee', child: Text('Employee')),
                    DropdownMenuItem(value: 'admin', child: Text('Admin')),
                  ],
                  onChanged: (v) => setDialogState(() => role = v!),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<int>(
                  initialValue: deptId,
                  style: DS.body,
                  decoration: const InputDecoration(labelText: 'Department'),
                  dropdownColor: DS.surface,
                  items: _departments
                      .map((d) => DropdownMenuItem(value: d.deptId, child: Text(d.deptName)))
                      .toList(),
                  onChanged: (v) => setDialogState(() => deptId = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: GoogleFonts.inter(color: DS.textSecondary)),
            ),
            ElevatedButton(
              onPressed: () async {
                if (usernameCtrl.text.isEmpty || passwordCtrl.text.isEmpty) return;
                try {
                  await ApiService.createUser(
                    username: usernameCtrl.text.trim(),
                    password: passwordCtrl.text,
                    role: role,
                    deptId: deptId ?? 1,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  _load();
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                      content: Text(friendlyErrorMessage(e)),
                      backgroundColor: DS.rose,
                    ));
                  }
                }
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
  }

  List<AppUser> get _filteredUsers {
    return _users.where((u) {
      final matchesSearch = _searchQuery.isEmpty ||
          u.username.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          u.userId.toString().contains(_searchQuery);
      final matchesDept = _selectedDeptFilter == 'All' ||
          (u.deptName != null && u.deptName!.toLowerCase() == _selectedDeptFilter.toLowerCase());
      return matchesSearch && matchesDept;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final adminsCount = _users.where((u) => u.role == 'admin').length;
    final empCount = _users.where((u) => u.role != 'admin').length;
    final activeCount = _users.where((u) => u.isActive).length;
    final isMobile = MediaQuery.of(context).size.width < 600;

    return ColoredBox(
      color: DS.bg,
      child: SingleChildScrollView(
        padding: EdgeInsets.all(isMobile ? DS.s16 : DS.s24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              title: 'User Management',
              subtitle: 'Role-based access control, departmental partitions, and user credentials',
              action: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  RefreshIconButton(onTap: _load),
                  PrimaryButton(
                    label: 'Add New User',
                    icon: Icons.person_add,
                    onTap: _showCreateDialog,
                  ),
                ],
              ),
            ),
            const SizedBox(height: DS.s20),

            // ── Top Summary Strip ──
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 720;
                final items = [
                  _statChip(Icons.people_outline, DS.indigo, 'Total Users', '${_users.length}'),
                  _statChip(Icons.admin_panel_settings_outlined, DS.violet, 'Administrators', '$adminsCount'),
                  _statChip(Icons.badge_outlined, DS.cyan, 'Department Staff', '$empCount'),
                  _statChip(Icons.check_circle_outline, DS.emerald, 'Active Accounts', '$activeCount'),
                ];

                if (isWide) {
                  return Row(
                    children: [
                      for (var i = 0; i < items.length; i++) ...[
                        Expanded(child: items[i]),
                        if (i < items.length - 1) const SizedBox(width: DS.s12),
                      ],
                    ],
                  );
                }
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: items.map((w) => SizedBox(width: (constraints.maxWidth - 12) / 2, child: w)).toList(),
                );
              },
            ),
            const SizedBox(height: DS.s20),

            // ── Search & Filter Bar ──
            SurfaceCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: LayoutBuilder(builder: (_, c) {
                final searchField = TextField(
                  style: GoogleFonts.inter(fontSize: 13, color: DS.textPrimary),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Search user by username or ID...',
                    hintStyle: GoogleFonts.inter(fontSize: 12, color: DS.textMuted),
                    prefixIcon: const Icon(Icons.search, size: 16, color: DS.textSecondary),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  onChanged: (val) => setState(() => _searchQuery = val),
                );
                final chipsRow = SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _deptFilterChip('All'),
                      ..._departments.map((d) => _deptFilterChip(d.deptName)),
                    ],
                  ),
                );
                if (c.maxWidth < 520) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      searchField,
                      const SizedBox(height: 8),
                      chipsRow,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: searchField),
                    const SizedBox(width: 12),
                    chipsRow,
                  ],
                );
              }),
            ),
            const SizedBox(height: DS.s16),

            // ── Data Table / Content ──
            if (_loading)
              Column(children: List.generate(4, (_) => const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: ShimmerBox(height: 56),
              )))
            else if (_error != null)
              ErrorRetryCard(message: _error!, onRetry: _load)
            else if (_filteredUsers.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(60),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.person_search_outlined, color: DS.textMuted, size: 48),
                    const SizedBox(height: 12),
                    Text('No matching users found', style: DS.heading3),
                    const SizedBox(height: 4),
                    Text('Try adjusting your search query or department filter', style: DS.caption),
                  ]),
                ),
              )
            else
              LayoutBuilder(builder: (context, constraints) {
                final isMobile = constraints.maxWidth < 700;

                if (isMobile) {
                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _filteredUsers.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => _buildUserMobileCard(_filteredUsers[i]),
                  );
                }

                return SurfaceCard(
                  padding: EdgeInsets.zero,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(DS.r12),
                    child: Column(
                      children: [
                        // Header row
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: DS.s20, vertical: DS.s14),
                          decoration: const BoxDecoration(
                            color: DS.surface,
                            border: Border(bottom: BorderSide(color: DS.border)),
                          ),
                          child: Row(children: [
                            _headerCell('ID', flex: 1),
                            _headerCell('User Credentials', flex: 4),
                            _headerCell('Role Permission', flex: 3),
                            _headerCell('Department Vector Vault', flex: 3),
                            _headerCell('Account Status', flex: 2),
                            _headerCell('Action', flex: 2),
                          ]),
                        ),
                        // Data rows
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _filteredUsers.length,
                          separatorBuilder: (_, __) => const Divider(color: DS.border, height: 1),
                          itemBuilder: (_, i) => _buildUserRow(_filteredUsers[i]),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleUserStatus(AppUser u) async {
    try {
      if (u.isActive) {
        await ApiService.deactivateUser(u.userId);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Account for "${u.username}" deactivated'),
          backgroundColor: DS.amber,
        ));
      } else {
        await ApiService.activateUser(u.userId);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Account for "${u.username}" activated'),
          backgroundColor: DS.emerald,
        ));
      }
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(friendlyErrorMessage(e)),
        backgroundColor: DS.rose,
      ));
    }
  }

  Widget _buildUserMobileCard(AppUser u) {
    final isAdmin = u.role == 'admin';

    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      accentColor: u.isActive ? null : DS.rose,
      showTopBorder: !u.isActive,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: isAdmin ? DS.primarySolid : DS.surface,
                  borderRadius: BorderRadius.circular(DS.r8),
                  border: Border.all(color: isAdmin ? Colors.transparent : DS.border),
                ),
                child: Center(
                  child: Text(
                    u.username.isNotEmpty ? u.username[0].toUpperCase() : 'U',
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: isAdmin ? Colors.white : DS.textPrimary,
                    ),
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
                        Text(
                          u.username,
                          style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: DS.textPrimary),
                        ),
                        const SizedBox(width: 8),
                        Text('#${u.userId}', style: GoogleFonts.inter(fontSize: 11, color: DS.textMuted)),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Dept: ${u.deptName ?? 'Dept ${u.deptId}'}',
                      style: GoogleFonts.inter(fontSize: 11, color: DS.cyan),
                    ),
                  ],
                ),
              ),
              StatusChip(
                label: isAdmin ? 'ADMIN' : 'EMPLOYEE',
                color: isAdmin ? DS.indigo : DS.cyan,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: u.isActive ? DS.emerald.withOpacity(0.12) : DS.rose.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: (u.isActive ? DS.emerald : DS.rose).withOpacity(0.35)),
                ),
                child: Text(
                  u.isActive ? 'Active User' : 'Deactivated',
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: u.isActive ? DS.emerald : DS.rose),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _toggleUserStatus(u),
                icon: Icon(
                  u.isActive ? Icons.person_off_outlined : Icons.person_add_alt_1_outlined,
                  size: 14,
                ),
                label: Text(u.isActive ? 'Deactivate' : 'Activate'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: u.isActive ? DS.rose : DS.emerald,
                  side: BorderSide(color: (u.isActive ? DS.rose : DS.emerald).withOpacity(0.4)),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statChip(IconData icon, Color color, String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: DS.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DS.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: GoogleFonts.inter(fontSize: 10, color: DS.textSecondary)),
                const SizedBox(height: 2),
                Text(value, style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _deptFilterChip(String label) {
    final isSelected = _selectedDeptFilter.toLowerCase() == label.toLowerCase();
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: InkWell(
        onTap: () => setState(() => _selectedDeptFilter = label),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: isSelected ? DS.indigo : DS.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: isSelected ? DS.indigo : DS.border),
          ),
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
              color: isSelected ? Colors.white : DS.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _headerCell(String label, {int flex = 1}) => Expanded(
    flex: flex,
    child: Text(label, style: GoogleFonts.inter(
      fontSize: 11, fontWeight: FontWeight.w600,
      color: DS.textSecondary, letterSpacing: 0.5,
    )),
  );

  Widget _buildUserRow(AppUser u) {
    final isAdmin = u.role == 'admin';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: DS.s20, vertical: DS.s14),
      child: Row(children: [
        // ID
        Expanded(flex: 1, child: Text('#${u.userId}', style: GoogleFonts.inter(
          fontSize: 12, fontWeight: FontWeight.w600, color: DS.textMuted,
        ))),

        // Username with avatar
        Expanded(flex: 4, child: Row(children: [
          Container(
            width: 32, height: 32,
            decoration: BoxDecoration(
              color: isAdmin ? DS.primarySolid : DS.emerald,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(child: Text(
              u.username.isNotEmpty ? u.username[0].toUpperCase() : 'U',
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white),
            )),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(u.username, style: GoogleFonts.inter(
                fontSize: 13, fontWeight: FontWeight.w600, color: DS.textPrimary,
              )),
              Text(
                isAdmin ? 'Root Superuser' : 'Departmental Analyst',
                style: GoogleFonts.inter(fontSize: 10, color: DS.textSecondary),
              ),
            ],
          ),
        ])),

        // Role Badge
        Expanded(flex: 3, child: Align(
          alignment: Alignment.centerLeft,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: (isAdmin ? DS.indigo : DS.cyan).withOpacity(0.12),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: (isAdmin ? DS.indigo : DS.cyan).withOpacity(0.3)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isAdmin ? Icons.admin_panel_settings_outlined : Icons.person_outline,
                  size: 13,
                  color: isAdmin ? DS.indigo : DS.cyan,
                ),
                const SizedBox(width: 5),
                Text(
                  isAdmin ? 'ADMIN' : 'EMPLOYEE',
                  style: GoogleFonts.jetBrainsMono(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: isAdmin ? DS.indigo : DS.cyan,
                  ),
                ),
              ],
            ),
          ),
        )),

        // Department
        Expanded(flex: 3, child: Row(
          children: [
            const Icon(Icons.domain_outlined, size: 14, color: DS.textSecondary),
            const SizedBox(width: 6),
            Text(u.deptName ?? 'Unassigned', style: GoogleFonts.inter(
              fontSize: 12, fontWeight: FontWeight.w500, color: DS.textPrimary,
            )),
          ],
        )),

        // Status
        Expanded(flex: 2, child: Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: u.isActive ? DS.emerald : DS.rose,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              u.isActive ? 'Active' : 'Disabled',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: u.isActive ? DS.emerald : DS.rose,
              ),
            ),
          ],
        )),

        // Action
        Expanded(flex: 2, child: _buildUserAction(u)),
      ]),
    );
  }

  Widget _buildUserAction(AppUser u) {
    final isSelf = u.username.toLowerCase() == ApiService.username.toLowerCase();

    // You cannot deactivate your own active session
    if (isSelf) {
      return Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: DS.indigo.withOpacity(0.08),
            borderRadius: BorderRadius.circular(DS.r8),
            border: Border.all(color: DS.indigo.withOpacity(0.2)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.shield_outlined, size: 12, color: DS.indigo),
              const SizedBox(width: 4),
              Text(
                'You',
                style: GoogleFonts.inter(
                  fontSize: 11, fontWeight: FontWeight.w600,
                  color: DS.indigo,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Platform Owner (faizan) cannot be deactivated by anyone
    if (u.username.toLowerCase() == 'faizan') {
      return Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: DS.violet.withOpacity(0.08),
            borderRadius: BorderRadius.circular(DS.r8),
            border: Border.all(color: DS.violet.withOpacity(0.2)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.star_outline, size: 12, color: DS.violet),
              const SizedBox(width: 4),
              Text(
                'Owner',
                style: GoogleFonts.inter(
                  fontSize: 11, fontWeight: FontWeight.w600,
                  color: DS.violet,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: () => _toggleUserStatus(u),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: u.isActive ? DS.rose.withOpacity(0.08) : DS.emerald.withOpacity(0.08),
          borderRadius: BorderRadius.circular(DS.r8),
          border: Border.all(color: u.isActive ? DS.rose.withOpacity(0.25) : DS.emerald.withOpacity(0.25)),
        ),
        child: Text(
          u.isActive ? 'Deactivate' : 'Activate',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            fontSize: 11, fontWeight: FontWeight.w600,
            color: u.isActive ? DS.rose : DS.emerald,
          ),
        ),
      ),
    );
  }
}
