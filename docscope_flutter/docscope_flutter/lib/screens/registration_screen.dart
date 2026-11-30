import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import '../services/api_service.dart';
import '../widgets/theme.dart';

/// Public self-registration screen — no login required.
/// Companies fill this form to request access to DocScope.
class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _formKey = GlobalKey<FormState>();

  // Form controllers
  final _companyNameCtrl  = TextEditingController();
  final _adminNameCtrl    = TextEditingController();
  final _adminEmailCtrl   = TextEditingController();
  final _useCaseCtrl      = TextEditingController();

  String _selectedIndustry    = 'Technology';
  String _selectedEmployeeCount = '11-50';
  String _selectedPlan        = 'trial';
  String _selectedDeployment  = 'self_hosted';

  bool   _loading  = false;
  bool   _submitted = false;
  String _submitMessage = '';

  final List<String> _industries = [
    'Technology', 'Healthcare', 'Finance & Banking', 'Legal',
    'Education', 'Manufacturing', 'Retail', 'Government',
    'Real Estate', 'Consulting', 'Media & Entertainment', 'Other',
  ];

  final List<String> _employeeCounts = ['1-10', '11-50', '51-200', '201-500', '500+'];

  final List<Map<String, String>> _plans = [
    {'value': 'trial',        'label': 'Trial (Free · 14 days · 3 users · 10 docs)'},
    {'value': 'starter',      'label': 'Starter (\$29/mo · 10 users · 50 docs)'},
    {'value': 'professional', 'label': 'Professional (\$99/mo · 50 users · Unlimited docs)'},
    {'value': 'enterprise',   'label': 'Enterprise (Custom pricing)'},
  ];

  final List<Map<String, String>> _deploymentModels = [
    {'value': 'self_hosted', 'label': 'Self-Hosted — runs on your own server (Most Secure)'},
    {'value': 'cloud',       'label': 'Cloud-Hosted — we manage it for you'},
  ];

  @override
  void dispose() {
    _companyNameCtrl.dispose();
    _adminNameCtrl.dispose();
    _adminEmailCtrl.dispose();
    _useCaseCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!kIsWeb && ApiService.baseUrl.isEmpty) {
      _showError('Enter server address first');
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);

    try {
      final response = await http.post(
        Uri.parse('${ApiService.baseUrl}/owner/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'company_name':     _companyNameCtrl.text.trim(),
          'industry':         _selectedIndustry,
          'admin_name':       _adminNameCtrl.text.trim(),
          'admin_email':      _adminEmailCtrl.text.trim(),
          'employee_count':   _selectedEmployeeCount,
          'use_case':         _useCaseCtrl.text.trim(),
          'deployment_model': _selectedDeployment,
          'plan_requested':   _selectedPlan,
        }),
      ).timeout(const Duration(seconds: 15));

      final data = jsonDecode(response.body);
      if (!mounted) return;
      if (response.statusCode == 201) {
        setState(() {
          _submitted = true;
          _submitMessage = data['message'] ?? 'Request submitted successfully!';
        });
      } else {
        _showError(data['detail'] ?? 'Submission failed. Please try again.');
      }
    } catch (e) {
      if (mounted) _showError(friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: DS.rose),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DS.bg,
      appBar: AppBar(
        backgroundColor: DS.surface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: DS.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
          tooltip: 'Back to Login',
        ),
        title: Text(
          'Company Registration',
          style: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: DS.textPrimary,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              _buildHeader(),
              if (_submitted) _buildSuccessCard() else _buildForm(),
              _buildFooter(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      decoration: const BoxDecoration(
        color: DS.surface,
        border: Border(bottom: BorderSide(color: DS.border)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: DS.indigo.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.shield_rounded, color: Colors.white, size: 32),
              ),
              const SizedBox(width: 12),
              Text('DocScope', style: GoogleFonts.inter(fontSize: 28, fontWeight: FontWeight.w800, color: Colors.white)),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Secure AI Document Intelligence',
            style: GoogleFonts.inter(fontSize: 18, color: Colors.white70, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 8),
          Text(
            'Your documents. Your server. Zero data leaks.',
            style: GoogleFonts.inter(fontSize: 14, color: Colors.white54),
          ),
          const SizedBox(height: 32),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              _featurePill('100% On-Premise'),
              _featurePill('RBAC'),
              _featurePill('Anti-Hallucination'),
              _featurePill('Injection Guard'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _featurePill(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_circle_outline, size: 13, color: DS.emerald),
          const SizedBox(width: 6),
          Text(label, style: GoogleFonts.inter(fontSize: 12, color: Colors.white70)),
        ],
      ),
    );
  }

  Widget _buildSuccessCard() {
    return Container(
      margin: const EdgeInsets.all(24),
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: DS.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF16A34A).withOpacity(0.4)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF16A34A).withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 56),
          ),
          const SizedBox(height: 20),
          Text('Request Submitted!', style: GoogleFonts.inter(fontSize: 22, fontWeight: FontWeight.w700, color: DS.textPrimary)),
          const SizedBox(height: 12),
          Text(
            _submitMessage,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 14, color: DS.textSecondary, height: 1.6),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: DS.indigo.withOpacity(0.08), borderRadius: BorderRadius.circular(10)),
            child: Column(
              children: [
                Text('What happens next?', style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: DS.indigo)),
                const SizedBox(height: 8),
                _nextStep('1', 'Our team reviews your request (1-3 business days)'),
                _nextStep('2', 'You receive an approval email with setup instructions'),
                _nextStep('3', 'Upload your documents and start querying with AI'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _nextStep(String num, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 22, height: 22,
            decoration: const BoxDecoration(color: DS.indigo, shape: BoxShape.circle),
            child: Center(child: Text(num, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700))),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: GoogleFonts.inter(fontSize: 13, color: DS.textSecondary))),
        ],
      ),
    );
  }

  Widget _buildForm() {
    final isCompact = MediaQuery.of(context).size.width < 500;
    return Container(
      margin: EdgeInsets.all(isCompact ? 16 : 24),
      padding: EdgeInsets.all(isCompact ? 20 : 28),
      decoration: BoxDecoration(color: DS.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: DS.border)),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Request Access', style: GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.w700, color: DS.textPrimary)),
            const SizedBox(height: 4),
            Text('Fill in your company details. We\'ll review and respond within 1-3 business days.', style: GoogleFonts.inter(fontSize: 13, color: DS.textSecondary)),
            const SizedBox(height: 24),

            _sectionLabel('Company Information'),
            _buildTextField(_companyNameCtrl, 'Company Name', Icons.business_rounded, required: true),
            const SizedBox(height: 12),
            _buildDropdown('Industry', _selectedIndustry, _industries, (v) => setState(() => _selectedIndustry = v!)),
            const SizedBox(height: 12),
            _buildDropdown('Number of Employees', _selectedEmployeeCount, _employeeCounts, (v) => setState(() => _selectedEmployeeCount = v!)),

            const SizedBox(height: 20),
            _sectionLabel('Contact Details'),
            _buildTextField(_adminNameCtrl, 'Your Full Name', Icons.person_rounded, required: true),
            const SizedBox(height: 12),
            _buildTextField(_adminEmailCtrl, 'Work Email Address', Icons.email_rounded, required: true, isEmail: true),

            const SizedBox(height: 20),
            _sectionLabel('Plan & Deployment'),
            _buildDeploymentSelector(),
            const SizedBox(height: 12),
            _buildPlanSelector(),

            const SizedBox(height: 20),
            _sectionLabel('Use Case (Optional)'),
            TextFormField(
              controller: _useCaseCtrl,
              maxLines: 3,
              style: GoogleFonts.inter(color: DS.textPrimary, fontSize: 14),
              decoration: _inputDecoration('Briefly describe how you plan to use DocScope...', Icons.notes_rounded),
            ),

            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _loading ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: DS.indigo,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: _loading
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : Text('Submit Registration Request', style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(label, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: DS.indigo)),
    );
  }

  Widget _buildTextField(TextEditingController ctrl, String label, IconData icon, {bool required = false, bool isEmail = false}) {
    return TextFormField(
      controller: ctrl,
      style: GoogleFonts.inter(color: DS.textPrimary, fontSize: 14),
      decoration: _inputDecoration(label, icon),
      validator: (v) {
        if (required && (v == null || v.trim().isEmpty)) return '$label is required';
        if (isEmail && v != null && !v.contains('@')) return 'Enter a valid email address';
        return null;
      },
    );
  }

  Widget _buildDropdown(String label, String value, List<String> items, void Function(String?) onChanged) {
    return DropdownButtonFormField<String>(
      value: value,
      isExpanded: true,
      dropdownColor: DS.surface,
      style: GoogleFonts.inter(color: DS.textPrimary, fontSize: 14),
      decoration: _inputDecoration(label, Icons.arrow_drop_down_circle_rounded),
      items: items
          .map((e) => DropdownMenuItem(
                value: e,
                child: Text(e, overflow: TextOverflow.ellipsis),
              ))
          .toList(),
      onChanged: onChanged,
    );
  }

  Widget _buildDeploymentSelector() {
    return Column(
      children: _deploymentModels.map((m) {
        final isSelected = _selectedDeployment == m['value'];
        return GestureDetector(
          onTap: () => setState(() => _selectedDeployment = m['value']!),
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isSelected ? DS.indigo.withOpacity(0.1) : DS.bg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: isSelected ? DS.indigo : DS.border, width: isSelected ? 2 : 1),
            ),
            child: Row(
              children: [
                Icon(isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                    color: isSelected ? DS.indigo : DS.textSecondary, size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text(m['label']!, style: GoogleFonts.inter(fontSize: 13, color: isSelected ? DS.textPrimary : DS.textSecondary))),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPlanSelector() {
    return Column(
      children: _plans.map((p) {
        final isSelected = _selectedPlan == p['value'];
        return GestureDetector(
          onTap: () => setState(() => _selectedPlan = p['value']!),
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isSelected ? DS.violet.withOpacity(0.08) : DS.bg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: isSelected ? DS.violet : DS.border, width: isSelected ? 2 : 1),
            ),
            child: Row(
              children: [
                Icon(isSelected ? Icons.check_circle_rounded : Icons.circle_outlined,
                    color: isSelected ? DS.violet : DS.textSecondary, size: 18),
                const SizedBox(width: 10),
                Expanded(child: Text(p['label']!, style: GoogleFonts.inter(fontSize: 13, color: isSelected ? DS.textPrimary : DS.textSecondary))),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: GoogleFonts.inter(color: DS.textSecondary, fontSize: 13),
      prefixIcon: Icon(icon, color: DS.textSecondary, size: 18),
      filled: true,
      fillColor: DS.bg,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: DS.border)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: DS.border)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: DS.indigo, width: 2)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    );
  }

  Widget _buildFooter() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Text(
        '© 2026 DocScope · Built with privacy-first principles\nQuestions? Contact faizan@docscope.app',
        textAlign: TextAlign.center,
        style: GoogleFonts.inter(fontSize: 11, color: DS.textSecondary, height: 1.6),
      ),
    );
  }
}
