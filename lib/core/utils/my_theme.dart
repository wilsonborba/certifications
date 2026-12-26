import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:reports_view/reports_view.dart';

/// Backward-compatible color token aliases backed strictly by the canonical
/// Asodya v3 85/10/5 color system (`asodya_ui`).
///
/// Brand accents are restricted strictly to Purple, Green, Cyan, Obsidian
/// Black, and Ceramic White. Orange appears only inside semantic warning
/// status tokens (`AsodyaColors.lightSemantic.warning` / `darkSemantic.warning`).
abstract final class NovaColors {
  static const active = AsodyaColors.brandPurpleLight;
  static const activeHover = AsodyaColors.brandPurpleLightHover;
  static const activePressed = AsodyaColors.brandPurpleLightHover;
  static const onActive = AsodyaColors.ceramicWhite;
  static const surface1 = AsodyaColors.lightSurfaceL1;
  static const surface2 = AsodyaColors.lightCanvas;
  static const surface3 = AsodyaColors.lightSurfaceL2;
  static const text = AsodyaColors.lightInkPrimary;
  static const textSubtle = AsodyaColors.lightInkMuted;
  static const border = AsodyaColors.lightBorder;
  static const disabled = Color(0x330F172A);

  static const activeDark = AsodyaColors.brandPurpleDark;
  static const activeHoverDark = AsodyaColors.brandPurpleDarkHover;
  static const activePressedDark = AsodyaColors.brandPurpleDarkHover;
  static const onActiveDark = AsodyaColors.ceramicWhite;
  static const surface1Dark = AsodyaColors.darkSurfaceL1;
  static const surface2Dark = AsodyaColors.darkCanvas;
  static const surface3Dark = AsodyaColors.darkSurfaceL2;
  static const textDark = AsodyaColors.darkInkPrimary;
  static const textSubtleDark = AsodyaColors.darkInkMuted;
  static const borderDark = AsodyaColors.darkBorder;
  static const disabledDark = Color(0x33F7F8FA);

  static final positiveSurface = AsodyaColors.lightSemantic.success.restFill;
  static final positiveText = AsodyaColors.lightSemantic.success.restInk;
  static final warningSurface = AsodyaColors.lightSemantic.warning.restFill;
  static final warningText = AsodyaColors.lightSemantic.warning.restInk;
  static final negativeSurface = AsodyaColors.lightSemantic.danger.restFill;
  static final negativeGraphics = AsodyaColors.darkSemantic.danger.accent;
  static final negativeText = AsodyaColors.lightSemantic.danger.restInk;
  static final infoSurface = AsodyaColors.lightSemantic.info.restFill;
  static final infoText = AsodyaColors.lightSemantic.info.restInk;

  // Semantic accents mapped directly to Asodya v3 semantic status tokens.
  static final emerald = AsodyaColors.lightSemantic.success.accent;
  static final emeraldDark = AsodyaColors.darkSemantic.success.accent;
  static final emeraldSurface = AsodyaColors.lightSemantic.success.restFill;
  static final emeraldSurfaceDark = AsodyaColors.darkSemantic.success.restFill;
  static final emeraldBorder = AsodyaColors.lightSemantic.success.border;
  static final emeraldBorderDark = AsodyaColors.darkSemantic.success.border;

  static final blue = AsodyaColors.lightSemantic.info.accent;
  static final blueDark = AsodyaColors.darkSemantic.info.accent;
  static final blueSurface = AsodyaColors.lightSemantic.info.restFill;
  static final blueSurfaceDark = AsodyaColors.darkSemantic.info.restFill;
  static final blueBorder = AsodyaColors.lightSemantic.info.border;
  static final blueBorderDark = AsodyaColors.darkSemantic.info.border;

  static final amber = AsodyaColors.lightSemantic.warning.accent;
  static final amberDark = AsodyaColors.darkSemantic.warning.accent;
  static final amberSurface = AsodyaColors.lightSemantic.warning.restFill;
  static final amberSurfaceDark = AsodyaColors.darkSemantic.warning.restFill;
  static final amberBorder = AsodyaColors.lightSemantic.warning.border;
  static final amberBorderDark = AsodyaColors.darkSemantic.warning.border;

  static final rose = AsodyaColors.lightSemantic.danger.accent;
  static final roseDark = AsodyaColors.darkSemantic.danger.accent;
  static final roseSurface = AsodyaColors.lightSemantic.danger.restFill;
  static final roseSurfaceDark = AsodyaColors.darkSemantic.danger.restFill;
  static final roseBorder = AsodyaColors.lightSemantic.danger.border;
  static final roseBorderDark = AsodyaColors.darkSemantic.danger.border;
}

/// Brightness-aware semantic palette backed by [AsodyaSemanticPalette].
class SemanticPalette {
  const SemanticPalette._(this.isDark, this._palette);

  factory SemanticPalette.of(BuildContext context) {
    final ext = AsodyaThemeExtension.of(context);
    return SemanticPalette._(ext.isDark, ext.colors.semantic);
  }

  final bool isDark;
  final AsodyaSemanticPalette _palette;

  Color get positive => _palette.success.accent;
  Color get positiveInk => _palette.success.restInk;
  Color get positiveBg => _palette.success.restFill;
  Color get positiveBorder => _palette.success.border;

  Color get info => _palette.info.accent;
  Color get infoInk => _palette.info.restInk;
  Color get infoBg => _palette.info.restFill;
  Color get infoBorder => _palette.info.border;

  Color get warning => _palette.warning.accent;
  Color get warningInk => _palette.warning.restInk;
  Color get warningBg => _palette.warning.restFill;
  Color get warningBorder => _palette.warning.border;

  Color get negative => _palette.danger.accent;
  Color get negativeInk => _palette.danger.restInk;
  Color get negativeBg => _palette.danger.restFill;
  Color get negativeBorder => _palette.danger.border;
}

/// Canonical Asodya v3 theme for Certifications built on `package:asodya_ui`.
///
/// Uses IBM Carbon + Fluent 2 crisp neutral surfaces, `6px` controls, `8px`
/// cards, `12px` modals, `Ubuntu Sans` + `IBM Plex Sans Thai` typography,
/// zero Visa pill rounding, zero glassmorphism blur, and
/// zero emoji fonts (Rule 30). The colorful landing animation stays isolated
/// inside `my_background.dart`.
abstract final class AppTheme {
  static const fontFamily = AsodyaTypography.uiFontFamily;
  static const fontFallback = AsodyaTypography.uiFontFallback;

  /// Canonical Fluent 2 / Asodya v3 corner radii.
  static const radiusTag = AsodyaRadius.tag;
  static const radiusSmall = AsodyaRadius.control;
  static const radiusLarge = AsodyaRadius.card;
  static const radiusModal = AsodyaRadius.modal;

  static ThemeData light({bool minimal3dMode = false}) => _enhance(
    AsodyaTheme.light(minimal3dMode: minimal3dMode),
    tokens: AsodyaColors.lightTokens,
    minimal3dMode: minimal3dMode,
  );

  static ThemeData dark({bool minimal3dMode = false}) => _enhance(
    AsodyaTheme.dark(minimal3dMode: minimal3dMode),
    tokens: AsodyaColors.darkTokens,
    minimal3dMode: minimal3dMode,
  );

  static ThemeData _enhance(
    ThemeData base, {
    required AsodyaColorTokens tokens,
    required bool minimal3dMode,
  }) {
    final isDark = tokens.brightness == Brightness.dark;
    final scheme = base.colorScheme.copyWith(
      primaryContainer: tokens.brandPurple.withValues(alpha: isDark ? 0.22 : 0.12),
      onPrimaryContainer: isDark ? tokens.inkPrimary : tokens.brandPurple,
      secondaryContainer: tokens.brandCyan.withValues(alpha: isDark ? 0.20 : 0.14),
      onSecondaryContainer: isDark ? tokens.inkPrimary : tokens.inkPrimary,
      surfaceContainerLow: tokens.canvas,
      outline: tokens.border,
      outlineVariant: tokens.border,
    );
    final label = (base.textTheme.labelLarge ?? const TextStyle()).copyWith(
      fontFamily: fontFamily,
      fontFamilyFallback: fontFallback,
      fontWeight: FontWeight.w600,
    );
    const controlShape = RoundedRectangleBorder(
      borderRadius: AsodyaRadius.controlBorder,
    );

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: tokens.canvas,
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.surfaceL1,
        foregroundColor: tokens.inkPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        shape: Border(bottom: BorderSide(color: tokens.border)),
      ),
      cardTheme: CardThemeData(
        color: tokens.surfaceL1,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AsodyaRadius.cardBorder,
          side: BorderSide(color: tokens.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tokens.surfaceL1,
        surfaceTintColor: Colors.transparent,
        elevation: isDark ? 0 : 4,
        shape: RoundedRectangleBorder(
          borderRadius: AsodyaRadius.modalBorder,
          side: BorderSide(color: tokens.border),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: tokens.surfaceL2,
        selectedColor: tokens.brandPurple.withValues(alpha: isDark ? 0.24 : 0.14),
        side: BorderSide(color: tokens.border),
        shape: const RoundedRectangleBorder(
          borderRadius: AsodyaRadius.tagBorder,
        ),
        labelStyle: base.textTheme.labelMedium,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(44, 42),
          backgroundColor: tokens.brandPurple,
          foregroundColor: tokens.onBrandPurple,
          elevation: 0,
          shape: controlShape,
          textStyle: label,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(44, 42),
          backgroundColor: tokens.brandPurple,
          foregroundColor: tokens.onBrandPurple,
          elevation: 0,
          shape: controlShape,
          textStyle: label,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(44, 42),
          foregroundColor: tokens.inkPrimary,
          side: BorderSide(color: tokens.border),
          shape: controlShape,
          textStyle: label,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: tokens.brandPurple,
          minimumSize: const Size(44, 40),
          shape: controlShape,
          textStyle: label,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: const WidgetStatePropertyAll(controlShape),
          side: WidgetStatePropertyAll(BorderSide(color: tokens.border)),
        ),
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStatePropertyAll(tokens.surfaceL2),
        dividerThickness: 1,
        horizontalMargin: 16,
        columnSpacing: 20,
        headingTextStyle: base.textTheme.labelMedium?.copyWith(
          color: tokens.inkMuted,
          fontWeight: FontWeight.w600,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: tokens.border,
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: tokens.brandPurple,
        linearTrackColor: tokens.surfaceL2,
      ),
      extensions: [
        ...base.extensions.values,
        AsodyaCyber3dTheme(minimal3dMode: minimal3dMode),
        ReportPalette(
          canvas: tokens.canvas,
          surface: tokens.surfaceL1,
          surfaceAlt: tokens.surfaceL2,
          border: tokens.border,
          textPrimary: tokens.inkPrimary,
          textMuted: tokens.inkMuted,
          accent: tokens.brandPurple,
          onAccent: tokens.onBrandPurple,
          positive: tokens.semantic.success.accent,
          warning: tokens.semantic.warning.accent,
          negative: tokens.semantic.danger.accent,
          info: tokens.semantic.info.accent,
          caution: tokens.semantic.caution.accent,
          series: isDark
              ? const [
                  AsodyaColors.brandPurpleDark,
                  AsodyaColors.brandCyanDark,
                  AsodyaColors.brandGreenDark,
                  Color(0xFF60A5FA),
                  Color(0xFFF43F5E),
                  Color(0xFF2DD4BF),
                  Color(0xFFA78BFA),
                  AsodyaColors.darkInkMuted,
                ]
              : const [
                  AsodyaColors.brandPurpleLight,
                  AsodyaColors.brandCyanLight,
                  AsodyaColors.brandGreenLight,
                  Color(0xFF2563EB),
                  Color(0xFFDC2626),
                  Color(0xFF0D9488),
                  Color(0xFF4F46E5),
                  AsodyaColors.lightInkMuted,
                ],
        ),
      ],
    );
  }
}

bool _licensesAdded = false;

/// Adds the font licences to the licence page of the application.
void registerDesignLicenses() {
  if (_licensesAdded) return;
  _licensesAdded = true;
  const base = 'lib/presentation/assets/fonts';
  LicenseRegistry.addLicense(() async* {
    for (final (package, file) in const [
      ('Ubuntu Sans', '$base/UbuntuSans-LICENCE.txt'),
      ('IBM Plex Sans Thai', '$base/IBMPlexSansThai-LICENSE.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([
        package,
      ], await rootBundle.loadString(file));
    }
  });
}
