import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// ═══════════════════════════════════════════════════════════
//  DocScope Design System — Sovereign Enterprise Theme
// ═══════════════════════════════════════════════════════════

class DS {
  // ── Core palette ──
  static const Color bg        = Color(0xFF090D16);   // Deep Slate Navy
  static const Color surface   = Color(0xFF111827);   // Charcoal Slate
  static const Color card      = Color(0xFF1E293B);   // Bordered Slate
  static const Color border    = Color(0xFF334155);   // Subtle 1px border

  // ── Accent & semantic colors ──
  static const Color primary      = Color(0xFF3B82F6); // Executive Royal Blue
  static const Color primarySolid = Color(0xFF2563EB); // High-contrast button fill
  static const Color secondary    = Color(0xFF06B6D4); // Cyan Teal
  static const Color cyan         = secondary;
  static const Color emerald      = Color(0xFF10B981); // Success
  static const Color amber        = Color(0xFFF59E0B); // Warning
  static const Color rose         = Color(0xFFEF4444); // Danger

  // ── Text (WCAG AA/AAA verified) ──
  static const Color textPrimary   = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted     = Color(0xFF94A3B8);
  static const Color roseText      = Color(0xFFFCA5A5); // High-contrast error text on dark cards (>9:1)

  // ── Text styles ──
  static TextStyle heading1 = GoogleFonts.inter(
    fontSize: 24, fontWeight: FontWeight.w600, color: textPrimary,
    letterSpacing: -0.3,
  );
  static TextStyle heading2 = GoogleFonts.inter(
    fontSize: 18, fontWeight: FontWeight.w600, color: textPrimary,
    letterSpacing: -0.2,
  );
  static TextStyle heading3 = GoogleFonts.inter(
    fontSize: 16, fontWeight: FontWeight.w600, color: textPrimary,
  );
  static TextStyle body = GoogleFonts.inter(
    fontSize: 14, fontWeight: FontWeight.w400, color: textPrimary, height: 1.5,
  );
  static TextStyle caption = GoogleFonts.inter(
    fontSize: 12, fontWeight: FontWeight.w500, color: textSecondary,
  );
  static TextStyle mono = GoogleFonts.jetBrainsMono(
    fontSize: 12, color: textPrimary, height: 1.5,
  );

  // ── Radius (standardized 8 / 12 / 16) ──
  static const double r4  = 4;
  static const double r8  = 8;
  static const double r10 = 8;
  static const double r12 = 12;
  static const double r16 = 16;
  static const double r24 = 16;

  // ── Spacings (8-point scale) ──
  static const double s4  = 4;
  static const double s8  = 8;
  static const double s12 = 12;
  static const double s14 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s32 = 32;
  static const double s48 = 48;

  // ── Subtle elevation shadow (non-glow) ──
  static const List<BoxShadow> cardElevation = [
    BoxShadow(
      color: Color(0x26000000),
      blurRadius: 8,
      offset: Offset(0, 2),
    ),
  ];

  // ── Theme ──
  static ThemeData get theme {
    final baseText = GoogleFonts.interTextTheme(ThemeData.dark().textTheme).copyWith(
      displaySmall: heading1,
      headlineMedium: heading1,
      titleLarge: heading2,
      titleMedium: heading3,
      bodyMedium: body,
      bodySmall: caption,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bg,
      primaryColor: primary,
      colorScheme: const ColorScheme.dark(
        primary: primary,
        secondary: secondary,
        surface: surface,
        error: rose,
        onPrimary: textPrimary,
        onSecondary: bg,
        onSurface: textPrimary,
        onError: textPrimary,
      ),
      textTheme: baseText,
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(r12),
          side: const BorderSide(color: border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(r16),
          side: const BorderSide(color: border),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primarySolid,
          foregroundColor: textPrimary,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(r8)),
          elevation: 0,
          textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(r8),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(r8),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(r8),
          borderSide: const BorderSide(color: primary, width: 2),
        ),
        labelStyle: const TextStyle(color: textSecondary),
        hintStyle: const TextStyle(color: textSecondary),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      dividerColor: border,
      iconTheme: const IconThemeData(color: textSecondary),
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        elevation: 0,
        titleTextStyle: GoogleFonts.inter(
          fontSize: 18, fontWeight: FontWeight.w600, color: textPrimary,
        ),
      ),
    );
  }

  // Color aliases mapped strictly to the non-purple Enterprise palette
  static const Color indigo      = primary;
  static const Color violet      = secondary;
  static const Color primaryDark = primarySolid;
  static const Color background  = bg;
  static const Color success     = emerald;
  static const Color warning     = amber;
  static const Color danger      = rose;
  static const Color info        = secondary;
  static const Color cardBorder  = border;
}

typedef DocScopeTheme = DS;

// ═══════════════════════════════════════════════════════════
//  Solid Surface Card
// ═══════════════════════════════════════════════════════════

class SurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? accentColor;
  final double radius;
  final bool showTopBorder;

  const SurfaceCard({
    super.key,
    required this.child,
    this.padding,
    this.accentColor,
    this.radius = DS.r12,
    this.showTopBorder = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: DS.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: DS.border),
        boxShadow: DS.cardElevation,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(
          children: [
            if (showTopBorder && accentColor != null)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 3,
                child: ColoredBox(color: accentColor!),
              ),
            Padding(
              padding: padding ?? const EdgeInsets.all(DS.s20),
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  Primary Action Button
// ═══════════════════════════════════════════════════════════

class PrimaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool loading;
  final Color color;
  final double height;

  const PrimaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.loading = false,
    this.color = DS.primarySolid,
    this.height = 48,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ElevatedButton(
        onPressed: loading ? null : onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          disabledBackgroundColor: DS.border,
          foregroundColor: DS.textPrimary,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DS.r8),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20),
        ),
        child: loading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: DS.textPrimary,
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 18, color: DS.textPrimary),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    label,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: DS.textPrimary,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  Animated Stat Card
// ═══════════════════════════════════════════════════════════

class AnimatedStatCard extends StatefulWidget {
  final String title;
  final int value;
  final IconData icon;
  final Color color;
  final String? subtitle;

  const AnimatedStatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    this.color = DS.primary,
    this.subtitle,
  });

  @override
  State<AnimatedStatCard> createState() => _AnimatedStatCardState();
}

class _AnimatedStatCardState extends State<AnimatedStatCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _countAnim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
    _countAnim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutExpo);
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        final count = (_countAnim.value * widget.value).round();
        return SurfaceCard(
          showTopBorder: true,
          accentColor: widget.color,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: widget.color.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(DS.r8),
                    border: Border.all(color: widget.color.withOpacity(0.35)),
                  ),
                  child: Icon(widget.icon, color: widget.color, size: 20),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: DS.surface,
                    borderRadius: BorderRadius.circular(DS.r8),
                    border: Border.all(color: DS.border),
                  ),
                  child: Text(
                    'LIVE',
                    style: GoogleFonts.inter(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: DS.emerald,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 16),
              Text(
                count.toString(),
                style: GoogleFonts.inter(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  color: DS.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(widget.title, style: DS.caption),
              if (widget.subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  widget.subtitle!,
                  style: GoogleFonts.inter(fontSize: 11, color: DS.textSecondary),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  Risk Badge
// ═══════════════════════════════════════════════════════════

class RiskBadge extends StatelessWidget {
  final int score;
  const RiskBadge({super.key, required this.score});

  Color get _color {
    if (score >= 70) return DS.rose;
    if (score >= 35) return DS.amber;
    return DS.emerald;
  }

  String get _label {
    if (score >= 70) return 'HIGH RISK';
    if (score >= 35) return 'MEDIUM';
    return 'SAFE';
  }

  IconData get _icon {
    if (score >= 70) return Icons.gpp_bad_outlined;
    if (score >= 35) return Icons.gpp_maybe_outlined;
    return Icons.verified_outlined;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: _color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(DS.r8),
        border: Border.all(color: _color.withOpacity(0.35)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(_icon, size: 13, color: _color),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            'Injection: $score/100 $_label',
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: _color,
            ),
          ),
        ),
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  Faithfulness Badge
// ═══════════════════════════════════════════════════════════

class ScoreBadge extends StatelessWidget {
  final double score;
  final String label;
  const ScoreBadge({super.key, required this.score, required this.label});

  Color get _color {
    if (score >= 0.8) return DS.emerald;
    if (score >= 0.5) return DS.amber;
    return DS.rose;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: _color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(DS.r8),
        border: Border.all(color: _color.withOpacity(0.35)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.fact_check_outlined, size: 13, color: _color),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            '$label: ${(score * 100).toStringAsFixed(1)}%',
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: _color,
            ),
          ),
        ),
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  Sidebar Item
// ═══════════════════════════════════════════════════════════

class SidebarItem extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? badgeColor;

  const SidebarItem({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badgeColor,
  });

  @override
  State<SidebarItem> createState() => _SidebarItemState();
}

class _SidebarItemState extends State<SidebarItem> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.selected;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: active
                ? DS.primary.withOpacity(0.14)
                : (_hovering ? DS.card : Colors.transparent),
            borderRadius: BorderRadius.circular(DS.r8),
            border: active ? Border.all(color: DS.primary.withOpacity(0.35)) : null,
          ),
          child: Row(children: [
            Icon(
              widget.icon,
              size: 18,
              color: active ? DS.primary : (_hovering ? DS.textPrimary : DS.textSecondary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                widget.label,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                  color: active ? DS.primary : (_hovering ? DS.textPrimary : DS.textSecondary),
                ),
              ),
            ),
            if (widget.badgeColor != null)
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: widget.badgeColor,
                  shape: BoxShape.circle,
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  Section Header
// ═══════════════════════════════════════════════════════════

class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? action;

  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 620;
        if (isMobile) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: DS.heading2, softWrap: true),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(subtitle!, style: DS.caption, softWrap: true),
              ],
              if (action != null) ...[
                const SizedBox(height: 12),
                action!,
              ],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: DS.heading2),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(subtitle!, style: DS.caption),
                  ],
                ],
              ),
            ),
            if (action != null) ...[
              const SizedBox(width: 12),
              action!,
            ],
          ],
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  Status Chip
// ═══════════════════════════════════════════════════════════

class StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const StatusChip({super.key, required this.label, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(DS.r8),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
        ],
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  Loading Placeholder Box (Flat Pulse)
// ═══════════════════════════════════════════════════════════

class ShimmerBox extends StatefulWidget {
  final double width;
  final double height;
  final double radius;
  const ShimmerBox({
    super.key,
    this.width = double.infinity,
    this.height = 80,
    this.radius = DS.r12,
  });

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: Color.lerp(DS.surface, DS.card, _ctrl.value),
          borderRadius: BorderRadius.circular(widget.radius),
          border: Border.all(color: DS.border),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  Friendly Offline / Network Error Helpers
// ═══════════════════════════════════════════════════════════

/// Maps raw socket/HTTP client exceptions to concise user-facing messages.
String friendlyErrorMessage(Object error) {
  final raw = error
      .toString()
      .replaceAll('Exception: ', '')
      .replaceAll('Network error: ', '')
      .trim();
  final lower = raw.toLowerCase();
  if (lower.contains('enter server address first')) {
    return 'Enter server address first';
  }
  if (lower.contains('clientexception') ||
      lower.contains('socketexception') ||
      lower.contains('socketconnection') ||
      lower.contains('network is unreachable') ||
      lower.contains('failed host lookup') ||
      lower.contains('connection refused') ||
      lower.contains('connection reset') ||
      lower.contains('connection timed out') ||
      lower.contains('handshakeexception') ||
      lower.contains('timeoutexception') ||
      lower.contains('errno = 101') ||
      lower.contains('errno = 111') ||
      lower.contains('xmlhttprequest error')) {
    return 'No connection to server. Check Wi-Fi and try again.';
  }
  return raw;
}

/// Standard 48x48dp accessible refresh icon button used in screen headers.
class RefreshIconButton extends StatelessWidget {
  final VoidCallback onTap;
  final String tooltip;

  const RefreshIconButton({
    super.key,
    required this.onTap,
    this.tooltip = 'Refresh',
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DS.r8),
        child: Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: DS.card,
            borderRadius: BorderRadius.circular(DS.r8),
            border: Border.all(color: DS.border),
          ),
          child: const Icon(Icons.refresh_rounded, size: 18, color: DS.textSecondary),
        ),
      ),
    );
  }
}

/// Shared high-contrast error state card with a Retry action button.
class ErrorRetryCard extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const ErrorRetryCard({
    super.key,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      showTopBorder: true,
      accentColor: DS.rose,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: DS.s16, horizontal: DS.s8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off_rounded, color: DS.rose, size: 38),
              const SizedBox(height: DS.s12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: DS.roseText,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: DS.s16),
              PrimaryButton(
                label: 'Retry',
                icon: Icons.refresh_rounded,
                onTap: onRetry,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
