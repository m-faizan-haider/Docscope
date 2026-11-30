import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/api_service.dart';
import '../widgets/theme.dart';

class OwnerRequestsScreen extends StatefulWidget {
  const OwnerRequestsScreen({super.key});

  @override
  State<OwnerRequestsScreen> createState() => _OwnerRequestsScreenState();
}

class _OwnerRequestsScreenState extends State<OwnerRequestsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  final _tabs = ['pending', 'approved', 'rejected'];

  final Map<String, List<dynamic>> _requestsByStatus = {
    'pending': [],
    'approved': [],
    'rejected': [],
  };
  final Map<String, bool> _loadingByStatus = {
    'pending': false,
    'approved': false,
    'rejected': false,
  };
  String _currentStatus = 'pending';
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    _tabCtrl.addListener(() {
      final nextStatus = _tabs[_tabCtrl.index];
      if (nextStatus != _currentStatus) {
        setState(() => _currentStatus = nextStatus);
        _loadRequests(nextStatus);
      }
    });
    _loadRequests('pending');

    // Live Webhook Sync: periodically check for new requests from landing page
    _pollTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (mounted && _currentStatus == 'pending') {
        _silentPoll();
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _silentPoll() async {
    try {
      final data = await ApiService.getRegistrationRequests(status: 'pending');
      if (mounted) {
        final prev = _requestsByStatus['pending'] ?? [];
        if (data.length > prev.length && prev.isNotEmpty) {
          _showSnack('New Inbound Quote Request Received from Website!');
        }
        setState(() => _requestsByStatus['pending'] = data);
      }
    } catch (_) {}
  }

  Future<void> _loadRequests([String? targetStatus]) async {
    final status = targetStatus ?? _currentStatus;
    setState(() => _loadingByStatus[status] = true);
    try {
      final data = await ApiService.getRegistrationRequests(status: status);
      if (mounted) setState(() => _requestsByStatus[status] = data);
    } catch (e) {
      _showSnack(friendlyErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _loadingByStatus[status] = false);
    }
  }

  void _showSnack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: GoogleFonts.inter(fontSize: 13)),
      backgroundColor: error ? DS.rose : DS.emerald,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ));
  }

  Future<void> _showApproveDialog(Map<String, dynamic> req) async {
    final usernameCtrl = TextEditingController(
      text: '${req['company_name'].toString().toLowerCase().replaceAll(' ', '_')}_admin',
    );
    final deptsCtrl = TextEditingController(text: 'HR, Finance, Operations');
    final downloadCtrl = TextEditingController(text: 'https://drive.google.com/drive/folders/docscope-enterprise-package');
    int daysValid = 365;
    bool sendEmail = true;

    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withOpacity(0.7),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          backgroundColor: DS.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: DS.border),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: DS.emerald.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.bolt_rounded, color: DS.emerald, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '1-Click Client Provisioner',
                      style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, color: DS.textPrimary),
                    ),
                    Text(
                      'Auto-generates license, credentials & dispatches email',
                      style: GoogleFonts.inter(fontSize: 11, color: DS.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: DS.bg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: DS.border),
                    ),
                    child: Column(
                      children: [
                        _infoRow('Company', req['company_name']),
                        _infoRow('Contact', req['admin_name']),
                        _infoRow('Email', req['admin_email']),
                        _infoRow('Plan Tier', (req['plan_requested'] ?? 'enterprise').toString().toUpperCase()),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _dialogLabel('Admin Username'),
                  const SizedBox(height: 6),
                  _dialogField(usernameCtrl, 'e.g. apex_admin'),
                  const SizedBox(height: 12),
                  _dialogLabel('Initial Department Vaults'),
                  const SizedBox(height: 6),
                  _dialogField(deptsCtrl, 'HR, Finance, Operations'),
                  const SizedBox(height: 12),
                  _dialogLabel('Turnkey Package Download Link (ZIP)'),
                  const SizedBox(height: 6),
                  _dialogField(downloadCtrl, 'https://drive.google.com/...'),
                  const SizedBox(height: 12),
                  _dialogLabel('License Key Validity Duration'),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: DS.bg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: DS.border),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        value: daysValid,
                        isExpanded: true,
                        dropdownColor: DS.surface,
                        style: GoogleFonts.inter(fontSize: 13, color: DS.textPrimary),
                        items: const [
                          DropdownMenuItem(value: 365, child: Text('365 Days (1-Year Enterprise)')),
                          DropdownMenuItem(value: 90, child: Text('90 Days (Quarterly Pilot)')),
                          DropdownMenuItem(value: 30, child: Text('30 Days (Evaluation Trial)')),
                          DropdownMenuItem(value: 3650, child: Text('3650 Days (Perpetual Sovereign License)')),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setDlgState(() => daysValid = val);
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  InkWell(
                    onTap: () => setDlgState(() => sendEmail = !sendEmail),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: sendEmail ? DS.emerald.withOpacity(0.08) : DS.bg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: sendEmail ? DS.emerald.withOpacity(0.4) : DS.border),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            sendEmail ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                            color: sendEmail ? DS.emerald : DS.textMuted,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Send Welcome Email with License Key & Credentials automatically',
                              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: sendEmail ? DS.emerald : DS.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Cancel', style: GoogleFonts.inter(color: DS.textSecondary)),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: DS.emerald,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              icon: const Icon(Icons.bolt_rounded, size: 18),
              onPressed: () => Navigator.pop(ctx, true),
              label: Text('1-Click Approve & Deliver', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true) return;

    final depts = deptsCtrl.text
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    try {
      final result = await ApiService.approveRequest(
        req['request_id'] as int,
        adminUsername: usernameCtrl.text.trim().isEmpty ? null : usernameCtrl.text.trim(),
        depts: depts.isEmpty ? null : depts,
        downloadLink: downloadCtrl.text.trim().isEmpty ? null : downloadCtrl.text.trim(),
        sendEmail: sendEmail,
        daysValid: daysValid,
      );
      await _loadRequests('pending');
      await _loadRequests('approved');
      if (mounted) _showDeliveryPackDialog(result, req);
    } catch (e) {
      _showSnack('Approval failed: ${friendlyErrorMessage(e)}', error: true);
    }
  }

  void _showDeliveryPackDialog(Map<String, dynamic> result, Map<String, dynamic> req) {
    final username = result['admin_username'] ?? '';
    final password = result['admin_password'] ?? '';
    final company = result['company_name'] ?? req['company_name'] ?? '';
    final licenseKey = result['license_key'] ?? '';
    final downloadLink = result['download_link'] ?? 'https://drive.google.com/drive/folders/docscope-enterprise-package';
    final emailSentTo = result['email_sent_to'] ?? req['admin_email'] ?? '';
    final emailDispatched = result['email_dispatched'] == true;
    final emailsEnabled = result['emails_enabled'] == true;

    final fullPackText = '''
======================================================
DOCSCOPE ENTERPRISE — CLIENT WELCOME & DELIVERY PACK
======================================================
Organization: $company
Recipient: $emailSentTo

1. DOWNLOAD TURNKEY INSTALLATION PACKAGE:
$downloadLink

2. CRYPTOGRAPHIC ENTERPRISE LICENSE KEY:
$licenseKey

3. ORGANIZATION ADMIN CREDENTIALS:
Portal URL: http://localhost:3000
Admin Username: $username
Master Password: $password

4. ZERO-COMMAND QUICKSTART:
1. Extract DocScope-Enterprise-v2.zip on your server or laptop.
2. Double-click "DocScope-Start.bat" (runs Docker quietly in background).
3. Browser opens automatically to http://localhost:3000.
4. Log in with admin credentials and enter your License Key!
======================================================''';

    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.75),
      builder: (ctx) => AlertDialog(
        backgroundColor: DS.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: DS.emerald.withOpacity(0.4)),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: DS.emerald.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.verified_rounded, color: DS.emerald, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Client Provisioned & Package Ready!',
                    style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, color: DS.emerald),
                  ),
                  Text(
                    'Enterprise on-premise environment configured for $company',
                    style: GoogleFonts.inter(fontSize: 11, color: DS.textSecondary),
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
                // Email Status Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: (emailDispatched && emailsEnabled)
                        ? DS.emerald.withOpacity(0.12)
                        : DS.cyan.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: (emailDispatched && emailsEnabled)
                          ? DS.emerald.withOpacity(0.4)
                          : DS.cyan.withOpacity(0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        (emailDispatched && emailsEnabled)
                            ? Icons.mark_email_read_rounded
                            : Icons.send_rounded,
                        color: (emailDispatched && emailsEnabled) ? DS.emerald : DS.cyan,
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          (emailDispatched && emailsEnabled)
                              ? 'Automated Welcome Email dispatched to $emailSentTo'
                              : 'Welcome Pack generated! Click below to copy and deliver to $emailSentTo',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: (emailDispatched && emailsEnabled) ? DS.emerald : DS.cyan,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Admin credentials
                _dialogLabel('Organization Admin Login'),
                const SizedBox(height: 6),
                _credRow('Username', username),
                const SizedBox(height: 6),
                _credRow('Password', password),
                const SizedBox(height: 12),

                // License Key Box
                _dialogLabel('Offline Cryptographic License Key (HMAC-SHA256)'),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: DS.bg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: DS.indigo.withOpacity(0.4)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.key_rounded, size: 14, color: DS.indigo),
                          const SizedBox(width: 6),
                          Text(
                            'Sovereign Air-Gapped Key',
                            style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: DS.indigo),
                          ),
                          const Spacer(),
                          IconButton(
                            icon: const Icon(Icons.copy_rounded, size: 15, color: DS.cyan),
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: licenseKey));
                              _showSnack('License key copied to clipboard');
                            },
                            tooltip: 'Copy Key',
                            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                            padding: EdgeInsets.zero,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        licenseKey,
                        style: GoogleFonts.firaCode(fontSize: 11, color: DS.cyan),
                        maxLines: 3,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Download link
                _dialogLabel('Client Download Link'),
                const SizedBox(height: 6),
                _credRow('Package URL', downloadLink),
                const SizedBox(height: 14),

                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: DS.amber.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: DS.amber.withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline_rounded, color: DS.amber, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'The client does not need to run commands. They extract the ZIP and double-click DocScope-Start.bat.',
                          style: GoogleFonts.inter(fontSize: 11, color: DS.amber),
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
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: DS.indigo,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            icon: const Icon(Icons.copy_all_rounded, size: 16),
            label: Text('Copy Full Delivery Pack', style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 13)),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: fullPackText));
              _showSnack('Full Client Welcome Pack copied! Ready to paste into email or WhatsApp.');
            },
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: DS.emerald,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: Text('Done', style: GoogleFonts.inter(fontWeight: FontWeight.w700, color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _showRejectDialog(Map<String, dynamic> req) async {
    final reasonCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withOpacity(0.7),
      builder: (ctx) => AlertDialog(
        backgroundColor: DS.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: DS.border),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: DS.rose.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.cancel_rounded, color: DS.rose, size: 20),
            ),
            const SizedBox(width: 12),
            Text(
              'Reject Request',
              style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, color: DS.textPrimary),
            ),
          ],
        ),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _infoRow('Company', req['company_name']),
              _infoRow('Requested by', req['admin_email']),
              const SizedBox(height: 16),
              _dialogLabel('Rejection Reason (optional)'),
              const SizedBox(height: 6),
              TextField(
                controller: reasonCtrl,
                maxLines: 3,
                style: GoogleFonts.inter(fontSize: 13, color: DS.textPrimary),
                decoration: InputDecoration(
                  hintText: 'e.g. Industry not supported in your region...',
                  hintStyle: GoogleFonts.inter(fontSize: 12, color: DS.textMuted),
                  filled: true,
                  fillColor: DS.bg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: DS.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: DS.border),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: GoogleFonts.inter(color: DS.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: DS.rose),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Reject', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await ApiService.rejectRequest(
        req['request_id'] as int,
        reasonCtrl.text.trim().isEmpty ? 'No reason provided.' : reasonCtrl.text.trim(),
      );
      _showSnack('Request rejected.');
      await _loadRequests('pending');
      await _loadRequests('rejected');
    } catch (e) {
      _showSnack('Rejection failed: ${friendlyErrorMessage(e)}', error: true);
    }
  }

  void _showClientDossierDialog(Map<String, dynamic> req) {
    final status = req['status'] as String? ?? 'pending';
    final statusColor = status == 'approved'
        ? DS.emerald
        : status == 'rejected'
            ? DS.rose
            : DS.amber;

    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.75),
      builder: (ctx) => AlertDialog(
        backgroundColor: DS.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: DS.border),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: DS.primarySolid,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.business_center_rounded, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    req['company_name'] ?? 'Client Dossier',
                    style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, color: DS.textPrimary),
                  ),
                  Text(
                    'Reference Quote: #DS-${req['request_id'] ?? 'N/A'}',
                    style: GoogleFonts.inter(fontSize: 11, color: DS.textSecondary),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: statusColor.withOpacity(0.4)),
              ),
              child: Text(
                status.toUpperCase(),
                style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w700, color: statusColor),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 500,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _dialogLabel('Organization & Deployment'),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: DS.bg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: DS.border),
                  ),
                  child: Column(
                    children: [
                      _infoRow('Company', req['company_name']),
                      _infoRow('Industry', req['industry']),
                      _infoRow('Size / Headcount', '${req['employee_count'] ?? '?'} employees'),
                      _infoRow('Deployment Mode', req['deployment_model'] == 'cloud' ? 'Managed Cloud' : '100% Air-Gapped / Self-Hosted'),
                      _infoRow('Plan Tier', (req['plan_requested'] ?? 'enterprise').toString().toUpperCase()),
                      if (req['company_id'] != null)
                        _infoRow('Tenant ID', '#${req['company_id']}'),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                _dialogLabel('Contact Person & Decision Maker'),
                const SizedBox(height: 6),
                _credRow('Name', req['admin_name'] ?? 'N/A'),
                const SizedBox(height: 6),
                _credRow('Work Email', req['admin_email'] ?? 'N/A'),
                const SizedBox(height: 14),

                _dialogLabel('Business Purpose & Use Case'),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: DS.indigo.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: DS.indigo.withOpacity(0.3)),
                  ),
                  child: Text(
                    (req['use_case'] != null && req['use_case'].toString().trim().isNotEmpty)
                        ? req['use_case'].toString()
                        : 'No specific use case noted by applicant.',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      height: 1.5,
                      color: DS.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                if (status == 'rejected' && (req['rejection_reason'] ?? '').isNotEmpty) ...[
                  _dialogLabel('Rejection Reason'),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: DS.rose.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: DS.rose.withOpacity(0.3)),
                    ),
                    child: Text(
                      req['rejection_reason'].toString(),
                      style: GoogleFonts.inter(fontSize: 12, color: DS.rose),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                Row(
                  children: [
                    Text(
                      'Requested on: ${_formatDate(req['created_at'])}',
                      style: GoogleFonts.inter(fontSize: 11, color: DS.textMuted),
                    ),
                    const Spacer(),
                    if (req['reviewed_at'] != null)
                      Text(
                        'Reviewed: ${_formatDate(req['reviewed_at'])}',
                        style: GoogleFonts.inter(fontSize: 11, color: DS.textMuted),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Close', style: GoogleFonts.inter(color: DS.textSecondary)),
          ),
          if (status == 'pending')
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: DS.emerald,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              icon: const Icon(Icons.bolt_rounded, size: 16),
              label: Text('1-Click Deliver', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
              onPressed: () {
                Navigator.pop(ctx);
                _showApproveDialog(req);
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 600;
    return Column(
      children: [
        // Header
        Container(
          padding: EdgeInsets.fromLTRB(isMobile ? 16 : 28, isMobile ? 16 : 28, isMobile ? 16 : 28, 0),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: DS.border)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isMobile) ...[
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: DS.primarySolid,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.pending_actions_rounded, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Registration Requests',
                            style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w800, color: DS.textPrimary),
                          ),
                          Text(
                            'Review and provision new company onboarding requests',
                            style: GoogleFonts.inter(fontSize: 12, color: DS.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _refreshButton(),
              ] else
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: DS.primarySolid,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.pending_actions_rounded, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Registration Requests',
                            style: GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.w800, color: DS.textPrimary),
                          ),
                          Text(
                            'Review and provision new company onboarding requests',
                            style: GoogleFonts.inter(fontSize: 12, color: DS.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _refreshButton(),
                  ],
                ),
              const SizedBox(height: 16),
              TabBar(
                controller: _tabCtrl,
                labelPadding: EdgeInsets.symmetric(horizontal: isMobile ? 4 : 16),
                tabs: [
                  _tab('Pending', Icons.hourglass_top_rounded, DS.amber),
                  _tab('Approved', Icons.check_circle_rounded, DS.emerald),
                  _tab('Rejected', Icons.cancel_rounded, DS.rose),
                ],
                indicatorColor: DS.indigo,
                indicatorWeight: 2,
                labelStyle: GoogleFonts.inter(fontSize: isMobile ? 12 : 13, fontWeight: FontWeight.w600),
                unselectedLabelStyle: GoogleFonts.inter(fontSize: isMobile ? 12 : 13, fontWeight: FontWeight.w500),
                labelColor: DS.textPrimary,
                unselectedLabelColor: DS.textSecondary,
              ),
            ],
          ),
        ),

        // Body
        Expanded(
          child: TabBarView(
            controller: _tabCtrl,
            children: _tabs.map((status) => _buildRequestList(status)).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildRequestList(String status) {
    final loading = _loadingByStatus[status] ?? false;
    final items = _requestsByStatus[status] ?? const [];
    if (loading && items.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: DS.indigo));
    }
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_rounded, size: 56, color: DS.textMuted),
            const SizedBox(height: 12),
            Text(
              'No $status requests',
              style: GoogleFonts.inter(fontSize: 15, color: DS.textSecondary),
            ),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(24),
      itemCount: items.length,
      itemBuilder: (ctx, i) => _buildRequestCard(items[i] as Map<String, dynamic>),
    );
  }

  Widget _buildRequestCard(Map<String, dynamic> req) {
    final status = req['status'] as String? ?? 'pending';
    final statusColor = status == 'approved'
        ? DS.emerald
        : status == 'rejected'
            ? DS.rose
            : DS.amber;

    final deploymentIcon = req['deployment_model'] == 'cloud'
        ? Icons.cloud_rounded
        : Icons.storage_rounded;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: DS.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: DS.border),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Card header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
            child: Row(
              children: [
                // Company icon
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: DS.primarySolid,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: Text(
                      ((req['company_name'] as String?) ?? '').trim().isNotEmpty
                          ? (req['company_name'] as String).trim()[0].toUpperCase()
                          : '?',
                      style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        req['company_name'] ?? '',
                        style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700, color: DS.textPrimary),
                      ),
                      Text(
                        '${req['industry'] ?? ''} • ${req['employee_count'] ?? '?'} employees',
                        style: GoogleFonts.inter(fontSize: 12, color: DS.textSecondary),
                      ),
                    ],
                  ),
                ),
                // Status badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: statusColor.withOpacity(0.4)),
                  ),
                  child: Text(
                    status.toUpperCase(),
                    style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w700, color: statusColor),
                  ),
                ),
              ],
            ),
          ),

          // Info grid
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _chip(Icons.person_rounded, req['admin_name'] ?? ''),
                _chip(Icons.email_rounded, req['admin_email'] ?? ''),
                _chip(deploymentIcon, req['deployment_model'] == 'cloud' ? 'Cloud' : 'Self-Hosted'),
                _chip(Icons.workspace_premium_rounded, (req['plan_requested'] ?? '').toString().toUpperCase()),
              ],
            ),
          ),

          if ((req['use_case'] ?? '').isNotEmpty) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: InkWell(
                onTap: () => _showClientDossierDialog(req),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: DS.bg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: DS.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '"${req['use_case']}"',
                          style: GoogleFonts.inter(fontSize: 12, color: DS.textSecondary, fontStyle: FontStyle.italic),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.open_in_new_rounded, size: 14, color: DS.cyan),
                    ],
                  ),
                ),
              ),
            ),
          ],

          // Actions
          if (status == 'pending') ...[
            const SizedBox(height: 14),
            const Divider(color: DS.border, height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text(
                      _formatDate(req['created_at']),
                      style: GoogleFonts.inter(fontSize: 11, color: DS.textMuted),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TextButton.icon(
                          onPressed: () => _showClientDossierDialog(req),
                          icon: const Icon(Icons.visibility_rounded, size: 15, color: DS.cyan),
                          label: Text('View Details', style: GoogleFonts.inter(color: DS.cyan, fontWeight: FontWeight.w600, fontSize: 13)),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _showRejectDialog(req),
                          icon: const Icon(Icons.close_rounded, size: 16, color: DS.rose),
                          label: Text('Reject', style: GoogleFonts.inter(color: DS.rose, fontWeight: FontWeight.w600)),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: DS.rose.withOpacity(0.4)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: () => _showApproveDialog(req),
                          icon: const Icon(Icons.bolt_rounded, size: 16),
                          label: Text('1-Click Deliver', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: DS.emerald,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    if (status == 'approved' && req['company_id'] != null)
                      Text(
                        'Company ID: #${req['company_id']}',
                        style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: DS.emerald),
                      )
                    else if (status == 'rejected' && (req['rejection_reason'] ?? '').isNotEmpty)
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: Text(
                          'Reason: ${req['rejection_reason']}',
                          style: GoogleFonts.inter(fontSize: 11, color: DS.roseText),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      )
                    else
                      const SizedBox.shrink(),
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TextButton.icon(
                          onPressed: () => _showClientDossierDialog(req),
                          icon: const Icon(Icons.visibility_rounded, size: 14, color: DS.cyan),
                          label: Text('View Dossier', style: GoogleFonts.inter(color: DS.cyan, fontWeight: FontWeight.w600, fontSize: 12)),
                        ),
                        Text(
                          _formatDate(req['reviewed_at'] ?? req['created_at']),
                          style: GoogleFonts.inter(fontSize: 11, color: DS.textMuted),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Helpers ──

  Widget _tab(String label, IconData icon, Color color) {
    return Tab(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 5),
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
  }

  Widget _chip(IconData icon, String label) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 320),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: DS.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: DS.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: DS.textMuted),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: GoogleFonts.inter(fontSize: 11, color: DS.textSecondary),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Text('$label: ', style: GoogleFonts.inter(fontSize: 12, color: DS.textSecondary)),
          Expanded(
            child: Text(
              '${value ?? ''}',
              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: DS.textPrimary),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _credRow(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: DS.bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: DS.border),
      ),
      child: Row(
        children: [
          Text('$label: ', style: GoogleFonts.inter(fontSize: 12, color: DS.textSecondary)),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: DS.cyan),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.copy_rounded, size: 15, color: DS.textMuted),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: value));
              _showSnack('$label copied');
            },
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            padding: EdgeInsets.zero,
          ),
        ],
      ),
    );
  }

  Widget _dialogLabel(String text) {
    return Text(text, style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500, color: DS.textSecondary));
  }

  Widget _dialogField(TextEditingController ctrl, String hint) {
    return TextField(
      controller: ctrl,
      style: GoogleFonts.inter(fontSize: 13, color: DS.textPrimary),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.inter(fontSize: 12, color: DS.textMuted),
        filled: true,
        fillColor: DS.bg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: DS.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: DS.border),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
    );
  }

  Widget _refreshButton() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: DS.emerald.withOpacity(0.12),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: DS.emerald.withOpacity(0.35)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  color: DS.emerald,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'Live Webhook Sync Active',
                style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: DS.emerald),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          onPressed: _loadRequests,
          icon: const Icon(Icons.refresh_rounded, size: 16),
          label: Text('Refresh', style: GoogleFonts.inter(fontSize: 13)),
          style: OutlinedButton.styleFrom(
            foregroundColor: DS.textSecondary,
            side: const BorderSide(color: DS.border),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
      ],
    );
  }

  String _formatDate(dynamic dateStr) {
    if (dateStr == null) return '';
    try {
      final dt = DateTime.parse(dateStr.toString()).toLocal();
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) {
      return dateStr.toString().substring(0, 10);
    }
  }
}
