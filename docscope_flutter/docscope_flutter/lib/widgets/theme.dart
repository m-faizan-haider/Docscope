import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// ═══════════════════════════════════════════════════════════
//  DocScope Design System — "Warm Graphite"
//
//  Principles:
//   • One warm neutral ramp for every surface, separated by
//     hairline borders instead of shadows or glow.
//   • One brand accent (clay). Green / amber / red / slate-blue
//     are reserved for status only, never for decoration.
//   • Two weights do the work (400 body, 500–600 emphasis).
//   • Serif page titles, sans UI, mono for code/IDs.
//   • Every text token clears WCAG AA (4.5:1) on `card`;
//     every *Solid fill clears 5:1 against white text.
// ═══════════════════════════════════════════════════════════

class DS {
  // ── Neutral ramp (warm graphite) ──
  static const Color bg        = Color(0xFF1A1917);   // page canvas
  static const Color surface   = Color(0xFF201F1C);   // sidebar, input bar, dialogs
  static const Color card      = Color(0xFF272623);   // cards, rows, inputs
  static const Color border    = Color(0xFF383631);   // 1px hairline
  static const Color hover     = Color(0xFF2E2D29);   // hover / selected neutral

  // ── Brand accent (clay) ──
  static const Color primary      = Color(0xFFE0896A); // text, icons, focus on dark (6.6:1)
  static const Color primarySolid = Color(0xFFB5512F); // filled buttons with white text (5.0:1)

  // ── Status colours: text-safe tones (≥4.5:1 on card) ──
  static const Color emerald   = Color(0xFF5FAF7E);   // success
  static const Color amber     = Color(0xFFD9A441);   // warning
  static const Color rose      = Color(0xFFE5625A);   // danger
  static const Color secondary = Color(0xFF7FA3CF);   // info (slate blue)
  static const Color cyan      = secondary;

  // ── Status colours: fill-safe tones (white text ≥5:1) ──
  static const Color emeraldSolid = Color(0xFF2E7D52);
  static const Color amberSolid   = Color(0xFF94650F);
  static const Color roseSolid    = Color(0xFFC0392F);
  static const Color infoSolid    = Color(0xFF3B679A);

  // ── Text ──
  static const Color textPrimary   = Color(0xFFEDEBE6); // 12.7:1 on card
  static const Color textSecondary = Color(0xFFB9B5AC); // 7.4:1 on card
  static const Color textMuted     = Color(0xFF9A968D); // 5.1:1 on card
  static const Color roseText      = Color(0xFFF2A9A2); // error copy on dark (7.9:1)

  // ── Font helpers (single source of truth for typefaces) ──
  //  Sizes below 11 are lifted to 11 and 700+ weights are
  //  softened to 600 so the whole app reads calm and legible.
  static double? _size(double? s) => s == null ? null : (s < 11 ? 11 : s);
  static FontWeight? _weight(FontWeight? w) {
    if (w == FontWeight.w700 || w == FontWeight.w800 || w == FontWeight.w900) {
      return FontWeight.w600;
    }
    return w;
  }

  static TextStyle sans({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? height,
    double? letterSpacing,
    FontStyle? fontStyle,
  }) =>
      GoogleFonts.ibmPlexSans(
        fontSize: _size(fontSize),
        fontWeight: _weight(fontWeight),
        color: color,
        height: height,
        letterSpacing: letterSpacing,
        fontStyle: fontStyle,
      );

  static TextStyle serif({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? height,
    double? letterSpacing,
  }) =>
      GoogleFonts.sourceSerif4(
        fontSize: fontSize,
        fontWeight: fontWeight ?? FontWeight.w500,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );

  static TextStyle mono({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? height,
    double? letterSpacing,
  }) =>
      GoogleFonts.ibmPlexMono(
        fontSize: _size(fontSize),
        fontWeight: _weight(fontWeight),
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );

  // ── Text styles ──
  static TextStyle heading1 = serif(fontSize: 28, color: textPrimary, height: 1.2, letterSpacing: -0.3);
  static TextStyle heading2 = serif(fontSize: 24, color: textPrimary, height: 1.25, letterSpacing: -0.2);
  static TextStyle heading3 = sans(fontSize: 15, fontWeight: FontWeight.w600, color: textPrimary);
  static TextStyle body     = sans(fontSize: 14, fontWeight: FontWeight.w400, color: textPrimary, height: 1.55);
  static TextStyle caption  = sans(fontSize: 13, fontWeight: FontWeight.w400, color: textSecondary, height: 1.45);
  static TextStyle mono12   = mono(fontSize: 12, color: textPrimary, height: 1.5);

  // ── Radius ──
  static const double r4  = 4;
  static const double r8  = 8;
  static const double r10 = 10;
  static const double r12 = 12;
  static const double r16 = 16;
  static const double r24 = 16;

  // ── Spacing (8-point scale) ──
  static const double s4  = 4;
  static const double s8  = 8;
  static const double s12 = 12;
  static const double s14 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s32 = 32;
  static const double s48 = 48;

  // Flat by design: separation comes from borders, not shadows.
  static const List<BoxShadow> cardElevation = [];

  // ── Theme ──
  static ThemeData get theme {
    final baseText = GoogleFonts.ibmPlexSansTextTheme(ThemeData.dark().textTheme).apply(
      bodyColor: textPrimary,
      displayColor: textPrimary,
    ).copyWith(
      displaySmall: heading1,
      headlineMedium: heading1,
      titleLarge: heading2,
      titleMedium: heading3,
      bodyMedium: body,
      bodySmall: caption,
    );

    final buttonText = sans(fontSize: 14, fontWeight: FontWeight.w500);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bg,
      canvasColor: surface,
      primaryColor: primary,
      hoverColor: hover,
      highlightColor: Colors.transparent,
      colorScheme: const ColorScheme.dark(
        primary: primary,
        onPrimary: bg,
        secondary: secondary,
        onSecondary: bg,
        surface: surface,
        onSurface: textPrimary,
        error: rose,
        onError: Colors.white,
        outline: border,
        outlineVariant: border,
        surfaceTint: Colors.transparent,
      ),
      textTheme: baseText,
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(r12),
          side: const BorderSide(color: border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: serif(fontSize: 20, color: textPrimary),
        contentTextStyle: body,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(r16),
          side: const BorderSide(color: border),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primarySolid,
          foregroundColor: Colors.white,
          disabledBackgroundColor: hover,
          disabledForegroundColor: textMuted,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(r8)),
          elevation: 0,
          shadowColor: Colors.transparent,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: const BorderSide(color: border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(r8)),
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          minimumSize: const Size(0, 40),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(r8)),
          textStyle: buttonText,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: textSecondary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(r8)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        isDense: false,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(r10),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(r10),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(r10),
          borderSide: const BorderSide(color: primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(r10),
          borderSide: const BorderSide(color: rose),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(r10),
          borderSide: const BorderSide(color: rose, width: 1.5),
        ),
        labelStyle: sans(fontSize: 14, color: textSecondary),
        floatingLabelStyle: sans(fontSize: 13, color: primary),
        hintStyle: sans(fontSize: 14, color: textMuted),
        prefixIconColor: textMuted,
        suffixIconColor: textMuted,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: primary,
        selectionColor: primary.withOpacity(0.30),
        selectionHandleColor: primary,
      ),
      dividerColor: border,
      dividerTheme: const DividerThemeData(color: border, thickness: 1, space: 1),
      iconTheme: const IconThemeData(color: textSecondary, size: 20),
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: const IconThemeData(color: textSecondary),
        titleTextStyle: sans(fontSize: 16, fontWeight: FontWeight.w600, color: textPrimary),
        shape: const Border(bottom: BorderSide(color: border)),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: surface,
        selectedItemColor: primary,
        unselectedItemColor: textMuted,
        selectedLabelStyle: sans(fontSize: 12, fontWeight: FontWeight.w600),
        unselectedLabelStyle: sans(fontSize: 12),
        elevation: 0,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: card,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        textStyle: body,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(r10),
          side: const BorderSide(color: border),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: const Color(0xFF3A3834),
          borderRadius: BorderRadius.circular(6),
        ),
        textStyle: sans(fontSize: 12, color: textPrimary),
        waitDuration: const Duration(milliseconds: 400),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: const Color(0xFF3A3834),
        contentTextStyle: sans(fontSize: 14, color: Colors.white),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(r10)),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: primary,
        linearTrackColor: border,
        circularTrackColor: Colors.transparent,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(textMuted.withOpacity(0.35)),
        radius: const Radius.circular(8),
        thickness: const WidgetStatePropertyAll(6.0),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? primarySolid : Colors.transparent,
        ),
        side: const BorderSide(color: textMuted, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : textMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? primarySolid : hover,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(border),
      ),
    );
  }

  // ── Legacy aliases (kept so every screen compiles unchanged) ──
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
//  Surface Card — flat, hairline border, no accent strip
// ═══════════════════════════════════════════════════════════

class SurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? accentColor;     // kept for API compatibility
  final double radius;
  final bool showTopBorder;     // kept for API compatibility (no longer drawn)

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
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Padding(
          padding: padding ?? const EdgeInsets.all(DS.s20),
          child: child,
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  Primary / Secondary Action Button
// ═══════════════════════════════════════════════════════════

class PrimaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool loading;
  final Color color;
  final double height;
  /// Quiet neutral button (bordered, no fill colour) for secondary actions.
  final bool secondary;

  const PrimaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.loading = false,
    this.color = DS.primarySolid,
    this.height = 44,
    this.secondary = false,
  });

  /// Maps text-tone status colours to their fill-safe equivalents so
  /// white labels always keep ≥5:1 contrast.
  Color get _fill {
    if (color == DS.emerald) return DS.emeraldSolid;
    if (color == DS.rose) return DS.roseSolid;
    if (color == DS.amber) return DS.amberSolid;
    if (color == DS.secondary) return DS.infoSolid;
    if (color == DS.primary) return DS.primarySolid;
    return color;
  }

  @override
  Widget build(BuildContext context) {
    final fg = secondary ? DS.textPrimary : Colors.white;
    return SizedBox(
      height: height,
      child: ElevatedButton(
        onPressed: loading ? null : onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: secondary ? DS.card : _fill,
          disabledBackgroundColor: secondary ? DS.card : DS.hover,
          foregroundColor: fg,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DS.r8),
            side: secondary ? const BorderSide(color: DS.border) : BorderSide.none,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
        child: loading
            ? SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: fg),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 17, color: secondary ? DS.textSecondary : fg),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    label,
                    style: DS.sans(fontSize: 14, fontWeight: FontWeight.w500, color: fg),
                  ),
                ],
              ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  Stat Card — label first, number second, colour only on icon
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
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
    _countAnim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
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
          padding: const EdgeInsets.symmetric(horizontal: DS.s20, vertical: DS.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(children: [
                Icon(widget.icon, color: widget.color, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.title,
                    style: DS.sans(fontSize: 13, fontWeight: FontWeight.w500, color: DS.textSecondary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              Text(
                count.toString(),
                style: DS.sans(
                  fontSize: 30,
                  fontWeight: FontWeight.w600,
                  color: DS.textPrimary,
                  height: 1.1,
                  letterSpacing: -0.5,
                ),
              ),
              if (widget.subtitle != null) ...[
                const SizedBox(height: 6),
                Text(
                  widget.subtitle!,
                  style: DS.sans(fontSize: 12, color: DS.textMuted),
                  overflow: TextOverflow.ellipsis,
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
//  Badges — soft pill, tinted fill, no outline
// ═══════════════════════════════════════════════════════════

class _Pill extends StatelessWidget {
  final Color color;
  final IconData? icon;
  final String text;
  const _Pill({required this.color, required this.text, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 5),
        ],
        Flexible(
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: DS.sans(fontSize: 12, fontWeight: FontWeight.w500, color: color),
          ),
        ),
      ]),
    );
  }
}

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
    return _Pill(color: _color, icon: _icon, text: 'Injection: $score/100 $_label');
  }
}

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
    return _Pill(
      color: _color,
      icon: Icons.fact_check_outlined,
      text: '$label: ${(score * 100).toStringAsFixed(1)}%',
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  Sidebar Item — neutral selection, accent only on the icon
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
    final fg = active || _hovering ? DS.textPrimary : DS.textSecondary;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: active ? DS.hover : (_hovering ? DS.card : Colors.transparent),
            borderRadius: BorderRadius.circular(DS.r8),
          ),
          child: Row(children: [
            Icon(widget.icon, size: 18, color: active ? DS.primary : fg),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                widget.label,
                style: DS.sans(
                  fontSize: 14,
                  fontWeight: active ? FontWeight.w500 : FontWeight.w400,
                  color: fg,
                ),
              ),
            ),
            if (widget.badgeColor != null)
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: widget.badgeColor, shape: BoxShape.circle),
              ),
          ]),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  Section Header — serif page title, quiet subtitle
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
        final titleStyle = isMobile ? DS.heading2.copyWith(fontSize: 22) : DS.heading1;
        final sub = DS.sans(fontSize: 14, color: DS.textSecondary, height: 1.45);
        if (isMobile) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: titleStyle, softWrap: true),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(subtitle!, style: sub, softWrap: true),
              ],
              if (action != null) ...[
                const SizedBox(height: 14),
                action!,
              ],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: titleStyle),
                  if (subtitle != null) ...[
                    const SizedBox(height: 6),
                    Text(subtitle!, style: sub),
                  ],
                ],
              ),
            ),
            if (action != null) ...[
              const SizedBox(width: 16),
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
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
        ],
        Text(
          label,
          style: DS.sans(fontSize: 11, fontWeight: FontWeight.w500, color: color, letterSpacing: 0.2),
        ),
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  Loading Placeholder Box (flat pulse)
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

/// Standard 44x44 accessible refresh icon button used in screen headers.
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
      child: Material(
        color: DS.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DS.r8),
          side: const BorderSide(color: DS.border),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(DS.r8),
          child: const SizedBox(
            width: 44,
            height: 44,
            child: Icon(Icons.refresh_rounded, size: 18, color: DS.textSecondary),
          ),
        ),
      ),
    );
  }
}

/// Shared error state card with a Retry action button.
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
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: DS.s16, horizontal: DS.s8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded, color: DS.textMuted, size: 32),
              const SizedBox(height: DS.s12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: DS.sans(fontSize: 14, color: DS.textPrimary, height: 1.5),
              ),
              const SizedBox(height: DS.s16),
              PrimaryButton(
                label: 'Retry',
                icon: Icons.refresh_rounded,
                secondary: true,
                onTap: onRetry,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
