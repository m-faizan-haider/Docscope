import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/api_service.dart';
import '../widgets/theme.dart';
import 'registration_screen.dart';

class LoginScreen extends StatefulWidget {
  final VoidCallback onLogin;
  const LoginScreen({super.key, required this.onLogin});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _usernameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _serverAddressCtrl = TextEditingController();
  final _userFocus = FocusNode();
  final _passFocus = FocusNode();
  bool _loading = false;
  String? _error;
  bool _obscure = true;

  late AnimationController _entranceCtrl;
  late Animation<double> _fadeIn;
  late Animation<Offset> _slideIn;

  @override
  void initState() {
    super.initState();
    _serverAddressCtrl.text = ApiService.baseUrl;

    _entranceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    _fadeIn = CurvedAnimation(parent: _entranceCtrl, curve: Curves.easeOut);
    _slideIn = Tween<Offset>(
      begin: const Offset(0, 0.03),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _entranceCtrl, curve: Curves.easeOut));

    _entranceCtrl.forward();
  }

  @override
  void dispose() {
    _entranceCtrl.dispose();
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    _serverAddressCtrl.dispose();
    _userFocus.dispose();
    _passFocus.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final serverAddr = _serverAddressCtrl.text.trim();
    if (!kIsWeb && serverAddr.isEmpty) {
      setState(() => _error = 'Enter server address first');
      return;
    }
    if (_usernameCtrl.text.trim().isEmpty || _passwordCtrl.text.isEmpty) {
      setState(() => _error = 'Please enter both username and password');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (!kIsWeb) {
        await ApiService.setBaseUrl(serverAddr);
      }
      await ApiService.login(_usernameCtrl.text.trim(), _passwordCtrl.text);
      widget.onLogin();
    } catch (e) {
      if (mounted) setState(() => _error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 980;
    final isCompactMobile = screenWidth < 460;

    return Scaffold(
      backgroundColor: DS.bg,
      body: ColoredBox(
        color: DS.bg,
        child: SafeArea(
          child: Row(
            children: [
              // ── Left panel: Enterprise Architecture & Security Showcase ──
              if (isDesktop)
                Expanded(
                  flex: 6,
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border(
                        right: BorderSide(color: DS.border.withOpacity(0.6)),
                      ),
                    ),
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 32),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 580),
                          child: FadeTransition(
                            opacity: _fadeIn,
                            child: _buildBrandShowcase(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              // ── Right panel: Secure Workspace Authentication ──
              Expanded(
                flex: 5,
                child: Container(
                  color: DS.surface.withOpacity(0.7),
                  child: Center(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.symmetric(
                        horizontal: isCompactMobile ? 16 : 36,
                        vertical: isCompactMobile ? 20 : 32,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: FadeTransition(
                          opacity: _fadeIn,
                          child: SlideTransition(
                            position: _slideIn,
                            child: _buildForm(isCompact: isCompactMobile),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBrandShowcase() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Top status pill
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: DS.emerald.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: DS.emerald.withOpacity(0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: DS.emerald,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'ENTERPRISE DOCUMENT VAULT • ON-PREMISE',
                style: GoogleFonts.jetBrainsMono(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: DS.emerald,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Brand Title
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: DS.primarySolid,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.shield_outlined,
                color: Colors.white,
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Text(
              'DocScope',
              style: GoogleFonts.inter(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: -0.8,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        Text(
          'Secure AI Document Intelligence Platform with role-based vector partitioning, real-time prompt injection filtering, and faithfulness validation.',
          style: GoogleFonts.inter(
            fontSize: 14,
            color: DS.textSecondary,
            height: 1.55,
          ),
        ),
        const SizedBox(height: 28),

        // 2x2 Security Architecture Grid
        LayoutBuilder(
          builder: (context, constraints) {
            final isCompact = constraints.maxWidth < 450;
            if (isCompact) {
              return Column(
                children: [
                  _specCard(
                    icon: Icons.gpp_good_outlined,
                    color: DS.indigo,
                    title: 'Adversarial Defense',
                    desc: '2-Layer ML & pattern filter (Threshold 70/100)',
                  ),
                  const SizedBox(height: 12),
                  _specCard(
                    icon: Icons.fact_check_outlined,
                    color: DS.emerald,
                    title: 'Hallucination Engine',
                    desc: 'Sentence-level Nomic cosine faithfulness scoring',
                  ),
                  const SizedBox(height: 12),
                  _specCard(
                    icon: Icons.lock_person_outlined,
                    color: DS.violet,
                    title: 'Departmental RBAC',
                    desc: 'Isolated vector spaces for HR, IT, Legal & Finance',
                  ),
                  const SizedBox(height: 12),
                  _specCard(
                    icon: Icons.hub_outlined,
                    color: DS.cyan,
                    title: 'Hybrid Retrieval',
                    desc: 'BM25 keyword matching + ChromaDB semantic fusion',
                  ),
                ],
              );
            }

            return Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _specCard(
                        icon: Icons.gpp_good_outlined,
                        color: DS.indigo,
                        title: 'Adversarial Defense',
                        desc: '2-Layer ML & pattern filter (Threshold 70/100)',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _specCard(
                        icon: Icons.fact_check_outlined,
                        color: DS.emerald,
                        title: 'Hallucination Engine',
                        desc: 'Sentence-level Nomic cosine faithfulness scoring',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _specCard(
                        icon: Icons.lock_person_outlined,
                        color: DS.violet,
                        title: 'Departmental RBAC',
                        desc: 'Isolated vector spaces for HR, IT, Legal & Finance',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _specCard(
                        icon: Icons.hub_outlined,
                        color: DS.cyan,
                        title: 'Hybrid Retrieval',
                        desc: 'BM25 keyword matching + ChromaDB semantic fusion',
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),

        const SizedBox(height: 24),

        // Compliance Guarantee Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: DS.card.withOpacity(0.6),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: DS.border),
          ),
          child: Row(
            children: [
              const Icon(Icons.verified_user_outlined, color: DS.emerald, size: 16),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '100% Air-Gapped • PostgreSQL 16 • ChromaDB 0.5 • Local Ollama',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: DS.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _specCard({
    required IconData icon,
    required Color color,
    required String title,
    required String desc,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: DS.card.withOpacity(0.7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DS.border.withOpacity(0.8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(icon, color: color, size: 15),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: DS.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            desc,
            style: GoogleFonts.inter(
              fontSize: 11,
              color: DS.textSecondary,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildForm({bool isCompact = false}) {
    return Container(
      padding: EdgeInsets.all(isCompact ? 20 : 28),
      decoration: BoxDecoration(
        color: DS.card.withOpacity(0.85),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DS.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.25),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: DS.indigo.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.vpn_key_outlined,
                  color: DS.indigo,
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Workspace Login',
                      style: GoogleFonts.inter(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: DS.textPrimary,
                      ),
                    ),
                    Text(
                      'Authenticate to your departmental enclave',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: DS.textSecondary,
                      ),
                      softWrap: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Username
          _fieldLabel('Username'),
          const SizedBox(height: 6),
          TextField(
            controller: _usernameCtrl,
            focusNode: _userFocus,
            style: GoogleFonts.inter(fontSize: 13, color: DS.textPrimary),
            decoration: InputDecoration(
              hintText: 'e.g. admin or employee_it',
              hintStyle: GoogleFonts.inter(fontSize: 12, color: DS.textMuted),
              prefixIcon: const Icon(Icons.person_outline, size: 16),
              prefixIconColor: DS.textSecondary,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
            onSubmitted: (_) => _passFocus.requestFocus(),
          ),
          const SizedBox(height: 16),

          // Password
          _fieldLabel('Password'),
          const SizedBox(height: 6),
          TextField(
            controller: _passwordCtrl,
            focusNode: _passFocus,
            obscureText: _obscure,
            style: GoogleFonts.inter(fontSize: 13, color: DS.textPrimary),
            decoration: InputDecoration(
              hintText: '••••••••',
              hintStyle: GoogleFonts.inter(fontSize: 12, color: DS.textMuted),
              prefixIcon: const Icon(Icons.lock_outline, size: 16),
              prefixIconColor: DS.textSecondary,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  size: 16,
                  color: DS.textSecondary,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            onSubmitted: (_) => _login(),
          ),
          const SizedBox(height: 16),

          // Server Address
          if (!kIsWeb) ...[
            _fieldLabel('Server Address'),
            const SizedBox(height: 6),
            TextField(
              controller: _serverAddressCtrl,
              style: GoogleFonts.inter(fontSize: 13, color: DS.textPrimary),
              decoration: InputDecoration(
                hintText: 'http://192.168.100.91:8080',
                hintStyle: GoogleFonts.inter(fontSize: 12, color: DS.textMuted),
                prefixIcon: const Icon(Icons.lan_outlined, size: 16),
                prefixIconColor: DS.textSecondary,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
              onSubmitted: (_) => _login(),
            ),
            const SizedBox(height: 4),
            Text(
              'Emulator: http://10.0.2.2:8080 · Phone (Wi-Fi): http://<laptop-ip>:8080',
              style: GoogleFonts.inter(fontSize: 10, color: DS.textMuted),
            ),
            const SizedBox(height: 16),
          ],
          const SizedBox(height: 4),

          // Error banner
          if (_error != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: DS.rose.withOpacity(0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: DS.rose.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: DS.rose, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _error!,
                      style: GoogleFonts.inter(fontSize: 12, color: DS.roseText),
                    ),
                  ),
                  TextButton(
                    onPressed: _loading ? null : _login,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      minimumSize: const Size(0, 36),
                    ),
                    child: Text(
                      'Retry',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: DS.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Submit Button
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: _loading ? null : _login,
              style: ElevatedButton.styleFrom(
                backgroundColor: DS.indigo,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                elevation: 0,
              ),
              child: _loading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Sign In to Workspace',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Icon(Icons.arrow_forward_rounded, size: 14),
                        ],
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 18),

          // 1-Click Fast Presentation Demo Logins
          Row(
            children: [
              Expanded(child: Divider(color: DS.border.withOpacity(0.4))),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  '1-CLICK DEMO ACCESS',
                  style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w700, color: DS.textMuted, letterSpacing: 0.5),
                ),
              ),
              Expanded(child: Divider(color: DS.border.withOpacity(0.4))),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              SizedBox(
                width: 145,
                child: _demoRolePill(
                  label: 'Faizan (Owner)',
                  icon: Icons.shield_rounded,
                  color: DS.indigo,
                  user: 'faizan',
                  pass: const String.fromEnvironment('DEMO_OWNER_PASS'),
                ),
              ),
              SizedBox(
                width: 145,
                child: _demoRolePill(
                  label: 'Apex (Admin)',
                  icon: Icons.apartment_rounded,
                  color: DS.emerald,
                  user: 'admin',
                  pass: const String.fromEnvironment('DEMO_ADMIN_PASS'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Divider
          Divider(color: DS.border.withOpacity(0.5)),
          const SizedBox(height: 10),

          // Register your company link
          InkWell(
            borderRadius: BorderRadius.circular(DS.r8),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const RegistrationScreen()),
              );
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        "New to DocScope? ",
                        style: GoogleFonts.inter(fontSize: 12, color: DS.textSecondary),
                      ),
                      Text(
                        "Register your company →",
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: DS.cyan,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  Widget _demoRolePill({
    required String label,
    required IconData icon,
    required Color color,
    required String user,
    required String pass,
  }) {
    return Material(
      color: color.withOpacity(0.08),
      borderRadius: BorderRadius.circular(DS.r8),
      child: InkWell(
        onTap: () {
          _usernameCtrl.text = user;
          if (pass.isNotEmpty) {
            _passwordCtrl.text = pass;
            _login();
          } else {
            _passwordCtrl.clear();
          }
        },
        borderRadius: BorderRadius.circular(DS.r8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(DS.r8),
            border: Border.all(color: color.withOpacity(0.35)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: color),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fieldLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: DS.textSecondary,
      ),
    );
  }
}
