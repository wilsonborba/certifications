import 'package:asodya_ui/asodya_ui.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_background.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Asodya v3 brand palette tokens for landing highlights.
///
/// Strictly obeys `AS3.LOGO.LOCKED`: ONLY Purple, Green, Cyan, Obsidian Black,
/// and Ceramic White. Zero Orange brand accents.
abstract final class AsodyaPalette {
  static const green = AsodyaColors.brandGreenDark;
  static const greenLight = AsodyaColors.brandGreenLight;
  static const purple = AsodyaColors.brandPurpleLight;
  static const purpleDark = AsodyaColors.brandPurpleDark;
  static const cyan = AsodyaColors.brandCyanDark;
  static const cyanLight = AsodyaColors.brandCyanLight;
  static const obsidian = AsodyaColors.obsidianSurface;
  static const night = AsodyaColors.darkCanvas;
}

/// A topic of the icon row and its dedicated `/learn/<id>` page.
class LandingTopic {
  const LandingTopic(
    this.id,
    this.icon,
    this.lightColor,
    this.darkColor,
    this.label,
    this.title,
    this.body,
    this.extras,
  );

  /// The page path segment: `/learn/<id>`.
  final String id;
  final AsodyaIconData icon;
  final Color lightColor;
  final Color darkColor;
  final String label, title;

  /// The facts of the topic page, as string keys.
  final List<String> body;

  /// Three small Spectrum 2 icons around the main tile on the topic page.
  final List<AsodyaIconData> extras;

  Color colorFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkColor : lightColor;

  Color onColorFor(Brightness brightness) {
    final bg = colorFor(brightness);
    return bg.computeLuminance() > 0.45
        ? AsodyaColors.darkCanvas
        : AsodyaColors.ceramicWhite;
  }
}

const landingTopics = <LandingTopic>[
  LandingTopic(
    'sources',
    AsodyaIcons.upload,
    AsodyaColors.brandGreenLight,
    AsodyaColors.brandGreenDark,
    'lpSourcesLabel',
    'lpSourcesTitle',
    ['lpSources1', 'lpSources2', 'lpSources3'],
    [AsodyaIcons.document, AsodyaIcons.volumeOn, AsodyaIcons.video],
  ),
  LandingTopic(
    'questions',
    AsodyaIcons.checkCircle,
    AsodyaColors.brandPurpleLight,
    AsodyaColors.brandPurpleDark,
    'lpQuestionsLabel',
    'lpQuestionsTitle',
    ['lpQuestions1', 'lpQuestions2', 'lpQuestions3'],
    [AsodyaIcons.note, AsodyaIcons.code, AsodyaIcons.layers],
  ),
  LandingTopic(
    'resume',
    AsodyaIcons.history,
    AsodyaColors.brandCyanLight,
    AsodyaColors.brandCyanDark,
    'lpResumeLabel',
    'lpResumeTitle',
    ['lpResume1', 'lpResume2', 'lpResume3'],
    [AsodyaIcons.edit, AsodyaIcons.save, AsodyaIcons.play],
  ),
  LandingTopic(
    'certificates',
    AsodyaIcons.shield,
    AsodyaColors.obsidianSurface,
    AsodyaColors.brandCyanDarkSecondary,
    'lpCertificatesLabel',
    'lpCertificatesTitle',
    ['lpCertificates1', 'lpCertificates2', 'lpCertificates3'],
    [AsodyaIcons.checkCircle, AsodyaIcons.link, AsodyaIcons.chartBar],
  ),
  LandingTopic(
    'privacy',
    AsodyaIcons.lock,
    AsodyaColors.brandPurpleLightHover,
    AsodyaColors.brandPurpleDarkHover,
    'lpPrivacyLabel',
    'lpPrivacyTitle',
    ['lpPrivacy1', 'lpPrivacy2', 'lpPrivacy3'],
    [AsodyaIcons.folder, AsodyaIcons.delete, AsodyaIcons.key],
  ),
];

/// Feature cards: Spectrum 2 icon, title, and revealable description.
const landingCards = <(AsodyaIconData, String, String)>[
  (AsodyaIcons.upload, 'lpCardFiles', 'lpCardFilesBody'),
  (AsodyaIcons.filter, 'lpCardPart', 'lpCardPartBody'),
  (AsodyaIcons.note, 'lpCardCited', 'lpCardCitedBody'),
  (AsodyaIcons.chartBar, 'lpCardVisual', 'lpCardVisualBody'),
  (AsodyaIcons.play, 'lpCardResume', 'lpCardResumeBody'),
  (AsodyaIcons.link, 'lpCardShare', 'lpCardShareBody'),
];

const landingMaxWidth = AsodyaSpacing.contentMaxWidth;

bool isNarrow(BuildContext context) => MediaQuery.sizeOf(context).width < 700;

/// Actions supplied to the landing page.
class LandingActions {
  const LandingActions({
    required this.onStart,
    required this.onWaitlist,
    this.onDownload,
    this.onBrowse,
  });

  final VoidCallback onStart;
  final VoidCallback onWaitlist;
  final VoidCallback? onDownload;
  final VoidCallback? onBrowse;
}

/// Width-limited section container preserving calm alternating surfaces.
class Section extends StatelessWidget {
  const Section({
    super.key,
    required this.child,
    this.color,
    this.top = 84,
    this.bottom = 84,
  });

  final Widget child;
  final Color? color;
  final double top, bottom;

  @override
  Widget build(BuildContext context) {
    final narrow = isNarrow(context);
    return Container(
      width: double.infinity,
      color: color ?? Theme.of(context).colorScheme.surface,
      padding: EdgeInsets.fromLTRB(
        narrow ? 20 : 48,
        narrow ? top * .66 : top,
        narrow ? 20 : 48,
        narrow ? bottom * .66 : bottom,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: landingMaxWidth),
          child: child,
        ),
      ),
    );
  }
}

/// Section heading with short lead copy at comfortable reading width.
class SectionHeading extends StatelessWidget {
  const SectionHeading(this.title, {super.key, this.lead, this.center = false});

  final String title;
  final String? lead;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final narrow = isNarrow(context);
    return Column(
      crossAxisAlignment: center
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            textAlign: center ? TextAlign.center : TextAlign.start,
            style: text.headlineMedium!.copyWith(
              fontSize: narrow ? 28 : 34,
              fontWeight: FontWeight.w700,
              height: 1.18,
            ),
          ),
        ),
        if (lead != null) ...[
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Text(
              lead!,
              textAlign: center ? TextAlign.center : TextAlign.start,
              style: text.bodyLarge!.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class LandingBody extends StatelessWidget {
  const LandingBody({super.key, required this.actions, required this.footer});

  final LandingActions actions;
  final Widget footer;

  @override
  Widget build(BuildContext context) {
    final ext = AsodyaThemeExtension.of(context);
    final colors = ext.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LandingHero(actions: actions),
        Section(
          key: const Key('topics-section'),
          color: colors.surfaceL1,
          child: Column(
            children: [
              SectionHeading(
                context.tr('lpRowTitle'),
                lead: context.tr('lpRowLead'),
                center: true,
              ),
              const SizedBox(height: 44),
              const TopicRow(),
            ],
          ),
        ),
        Section(
          key: const Key('cards-section'),
          color: colors.canvas,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeading(
                context.tr('whatCreate'),
                lead: context.tr('lpCardsHint'),
              ),
              const SizedBox(height: 36),
              const FeatureCardGrid(),
            ],
          ),
        ),
        Section(
          key: const Key('steps-section'),
          color: colors.surfaceL1,
          child: const StepsSection(),
        ),
        Section(
          key: const Key('mvp-section'),
          color: colors.canvas,
          child: MvpSection(actions: actions),
        ),
        Section(
          key: const Key('trust-section'),
          color: colors.surfaceL1,
          child: const TrustSection(),
        ),
        footer,
      ],
    );
  }
}

/// Strength of the page surface color at the center of the hero scrim.
const heroScrimAlpha = .82;

class HeroScrim extends StatelessWidget {
  const HeroScrim({super.key});

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, size) => DecoratedBox(
          key: const Key('hero-scrim'),
          decoration: BoxDecoration(
            gradient: RadialGradient(
              radius: 1.2,
              center: const Alignment(0, -.4),
              colors: [
                surface.withValues(alpha: heroScrimAlpha),
                surface.withValues(alpha: heroScrimAlpha),
                surface.withValues(alpha: 0),
              ],
              stops: const [0, .85, 1],
              transform: _StretchX(
                size.maxHeight == 0 ? 1 : size.maxWidth / size.maxHeight,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StretchX extends GradientTransform {
  const _StretchX(this.factor);

  final double factor;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final c = bounds.center;
    final x = factor.clamp(1.0, 3.0);
    return Matrix4.identity()
      ..translateByDouble(c.dx, c.dy, 0, 1)
      ..scaleByDouble(x, 1, 1, 1)
      ..translateByDouble(-c.dx, -c.dy, 0, 1);
  }
}

/// Landing hero preserving the animated colorful [LiquidMetalBackground] with
/// crisp Asodya v3 Fluent 2 / Carbon geometry.
class LandingHero extends StatelessWidget {
  const LandingHero({super.key, required this.actions});
  final LandingActions actions;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final wide = bounds.maxWidth >= 1000;
      final narrow = bounds.maxWidth < 700;
      final text = Theme.of(context).textTheme;
      final ext = AsodyaThemeExtension.of(context);
      final colors = ext.colors;

      final introduction = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('learnQuizCertified').toUpperCase(),
            style: text.labelMedium!.copyWith(
              letterSpacing: 1.4,
              color: colors.brandPurple,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          Semantics(
            header: true,
            child: Text(
              context.tr('welcomeTitle'),
              key: const Key('hero-title'),
              style: text.displayMedium!.copyWith(
                fontSize: narrow ? 38 : 48,
                fontWeight: FontWeight.w700,
                height: 1.08,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            context.tr('lpHeroSub'),
            style: text.titleMedium!.copyWith(
              height: 1.5,
              fontWeight: FontWeight.w400,
              color: colors.inkMuted,
            ),
          ),
          if (!wide) ...[
            const SizedBox(height: 24),
            const _WorkflowPreview(compact: true),
          ],
          const SizedBox(height: 26),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              FilledButton(
                key: const Key('hero-start'),
                onPressed: actions.onStart,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 16,
                  ),
                ),
                child: Text(context.tr('valPropCtaGetStarted')),
              ),
              if (actions.onBrowse != null)
                OutlinedButton(
                  key: const Key('hero-browse'),
                  onPressed: actions.onBrowse,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: colors.surfaceL1,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                  ),
                  child: Text(context.tr('workspaceBrowseQuizzes')),
                ),
            ],
          ),
          if (actions.onDownload != null) ...[
            const SizedBox(height: 14),
            TextButton.icon(
              key: const Key('hero-downloads'),
              onPressed: actions.onDownload,
              icon: const AsodyaIcon(AsodyaIcons.download, size: 16),
              label: Text(context.tr('lpDownloadApps')),
            ),
          ],
        ],
      );

      return Stack(
        key: const Key('landing-hero'),
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: LiquidMetalBackground(
                blobCount: narrow ? 6 : 10,
                blurSigma: 22,
                speed: 28,
              ),
            ),
          ),
          const Positioned.fill(child: HeroScrim()),
          Section(
            color: Colors.transparent,
            top: narrow ? 40 : 64,
            bottom: narrow ? 48 : 64,
            child: wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(flex: 6, child: introduction),
                      const SizedBox(width: 48),
                      const Expanded(flex: 5, child: _WorkflowPreview()),
                    ],
                  )
                : introduction,
          ),
        ],
      );
    },
  );
}

/// Factual workflow preview card using asymmetric `0px` left accent stripe
/// corners (`AS3.RULE.02`) and crisp `8px` Fluent 2 outer geometry.
class _WorkflowPreview extends StatelessWidget {
  const _WorkflowPreview({this.compact = false});
  final bool compact;

  static const steps = [
    (AsodyaIcons.document, 'landingFlowSources', 'landingPrepareBody'),
    (AsodyaIcons.checkCircle, 'landingFlowAssessment', 'landingAssessBody'),
    (AsodyaIcons.chartLine, 'landingFlowResults', 'landingReviewBody'),
  ];

  @override
  Widget build(BuildContext context) {
    final ext = AsodyaThemeExtension.of(context);
    final colors = ext.colors;

    if (compact) {
      return AsodyaCard(
        key: const Key('hero-workflow'),
        accentEdge: AsodyaAccentEdge.left,
        accentColor: colors.brandPurple,
        maxWidth: null,
        padding: const EdgeInsets.all(14),
        child: LayoutBuilder(
          builder: (context, bounds) => Wrap(
            spacing: 8,
            runSpacing: 12,
            children: [
              for (final step in steps)
                SizedBox(
                  width: (bounds.maxWidth - 16) / 3,
                  child: Column(
                    children: [
                      AsodyaIcon(step.$1, color: colors.brandPurple, size: 22),
                      const SizedBox(height: 8),
                      Text(
                        context.tr(step.$2),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return AsodyaCard(
      key: const Key('hero-workflow'),
      accentEdge: AsodyaAccentEdge.left,
      accentColor: colors.brandPurple,
      maxWidth: null,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('landingWorkflowTitle'),
            style: Theme.of(
              context,
            ).textTheme.titleLarge!.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 20),
          for (var i = 0; i < steps.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.brandPurple.withValues(alpha: 0.12),
                    borderRadius: AsodyaRadius.controlBorder,
                    border: Border.all(
                      color: colors.brandPurple.withValues(alpha: 0.28),
                    ),
                  ),
                  child: AsodyaIcon(
                    steps[i].$1,
                    size: 18,
                    color: colors.brandPurple,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr(steps[i].$2),
                        style: Theme.of(context).textTheme.titleMedium!
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.tr(steps[i].$3),
                        style: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.copyWith(color: colors.inkMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (i < steps.length - 1)
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 10,
                ),
                child: AsodyaIcon(
                  AsodyaIcons.chevronDown,
                  size: 16,
                  color: colors.inkMuted,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Visible interaction state for landing interactive regions.
enum Interaction { rest, hover, focus, pressed }

/// Pointer, keyboard, and press region with focus-visible ring.
class InteractiveRegion extends StatefulWidget {
  const InteractiveRegion({
    super.key,
    required this.onTap,
    required this.builder,
  });

  final VoidCallback? onTap;
  final Widget Function(BuildContext context, Interaction state) builder;

  @override
  State<InteractiveRegion> createState() => InteractiveState();
}

class InteractiveState extends State<InteractiveRegion> {
  bool _hover = false, _focus = false, _pressed = false;

  Interaction get state => _pressed
      ? Interaction.pressed
      : _focus &&
            FocusManager.instance.highlightMode ==
                FocusHighlightMode.traditional
      ? Interaction.focus
      : _hover
      ? Interaction.hover
      : Interaction.rest;

  @override
  Widget build(BuildContext context) => Focus(
    onFocusChange: (v) => setState(() => _focus = v),
    onKeyEvent: (node, event) {
      if (widget.onTap != null &&
          event is KeyDownEvent &&
          (event.logicalKey == LogicalKeyboardKey.enter ||
              event.logicalKey == LogicalKeyboardKey.space)) {
        widget.onTap!();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    },
    child: MouseRegion(
      cursor: widget.onTap == null
          ? MouseCursor.defer
          : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: widget.builder(context, state),
      ),
    ),
  );
}

Duration _motion(BuildContext context, int ms) =>
    MediaQuery.of(context).disableAnimations
    ? Duration.zero
    : Duration(milliseconds: ms);

/// Row of five topics using crisp `8px` Fluent 2 tiles and Asodya v3 colors.
class TopicRow extends StatelessWidget {
  const TopicRow({super.key});

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: isNarrow(context) ? 12 : 28,
    runSpacing: 24,
    children: [
      for (final topic in landingTopics)
        TopicTile(
          key: Key('topic-${topic.id}'),
          topic: topic,
          onOpen: () => Navigator.of(context).pushNamed('/learn/${topic.id}'),
        ),
    ],
  );
}

class TopicTile extends StatelessWidget {
  const TopicTile({super.key, required this.topic, required this.onOpen});

  final LandingTopic topic;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ext = AsodyaThemeExtension.of(context);
    final colors = ext.colors;
    final accent = topic.colorFor(brightness);
    final onAccent = topic.onColorFor(brightness);

    return Semantics(
      button: true,
      label: context.tr(topic.label),
      child: InteractiveRegion(
        onTap: onOpen,
        builder: (context, state) {
          final active = state != Interaction.rest;
          return SizedBox(
            width: 128,
            child: Column(
              children: [
                AnimatedScale(
                  duration: _motion(context, 160),
                  scale: state == Interaction.pressed
                      ? .96
                      : active
                      ? 1.05
                      : 1,
                  child: AnimatedContainer(
                    key: Key('topic-tile-${topic.id}'),
                    duration: _motion(context, 160),
                    width: 68,
                    height: 68,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: active ? accent : accent.withValues(alpha: .14),
                      borderRadius: AsodyaRadius.cardBorder,
                      border: Border.all(
                        color: state == Interaction.focus
                            ? colors.focusRing
                            : active
                            ? accent
                            : accent.withValues(alpha: .35),
                        width: state == Interaction.focus ? 2 : 1,
                      ),
                    ),
                    child: AsodyaIcon(
                      topic.icon,
                      size: 28,
                      color: active ? onAccent : accent,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  context.tr(topic.label),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleSmall!.copyWith(
                    fontWeight: FontWeight.w600,
                    decoration: active
                        ? TextDecoration.underline
                        : TextDecoration.none,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Feature cards with crisp `8px` Fluent 2 geometry and asymmetric `0px` top
/// accent stripe when hovered or focused (`AS3.RULE.02`).
class FeatureCardGrid extends StatelessWidget {
  const FeatureCardGrid({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final columns = c.maxWidth >= 900
          ? 3
          : c.maxWidth >= 560
          ? 2
          : 1;
      final width = (c.maxWidth - (columns - 1) * 16) / columns;
      return Wrap(
        spacing: 16,
        runSpacing: 16,
        children: [
          for (final (icon, title, body) in landingCards)
            SizedBox(
              width: width,
              child: FeatureCard(
                key: Key('card-$title'),
                icon: icon,
                title: context.tr(title),
                body: context.tr(body),
                alwaysOpen: columns == 1,
              ),
            ),
        ],
      );
    },
  );
}

class FeatureCard extends StatelessWidget {
  const FeatureCard({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.alwaysOpen = false,
  });

  final AsodyaIconData icon;
  final String title, body;
  final bool alwaysOpen;

  @override
  Widget build(BuildContext context) {
    final ext = AsodyaThemeExtension.of(context);
    final colors = ext.colors;
    final text = Theme.of(context).textTheme;

    return Semantics(
      label: title,
      hint: body,
      child: InteractiveRegion(
        onTap: () {},
        builder: (context, state) {
          final open = alwaysOpen || state != Interaction.rest;
          final showStripe = state != Interaction.rest;
          final borderRadius = AsodyaRadius.forAccentEdge(
            showStripe ? AsodyaAccentEdge.top : null,
            baseRadius: AsodyaRadius.card,
          );
          return AnimatedContainer(
            key: const Key('feature-card-surface'),
            duration: _motion(context, 180),
            decoration: BoxDecoration(
              color: state == Interaction.pressed
                  ? colors.surfaceL2
                  : colors.surfaceL1,
              borderRadius: borderRadius,
              border: Border.all(
                color: state == Interaction.focus
                    ? colors.focusRing
                    : colors.border,
                width: state == Interaction.focus ? 2 : 1,
              ),
            ),
            child: ClipRRect(
              borderRadius: borderRadius,
              child: Stack(
                children: [
                  if (showStripe)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: AsodyaRadius.accentStripeThickness,
                      child: ColoredBox(color: colors.brandPurple),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AsodyaIcon(icon, size: 24, color: colors.brandPurple),
                        const SizedBox(height: 14),
                        Text(
                          title,
                          style: text.titleLarge!.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (MediaQuery.of(context).disableAnimations)
                          _bodyBlock(open, text, colors)
                        else
                          AnimatedSize(
                            duration: _motion(context, 180),
                            alignment: Alignment.topCenter,
                            child: _bodyBlock(open, text, colors),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _bodyBlock(bool open, TextTheme text, AsodyaColorTokens colors) => open
      ? Padding(
          key: const Key('feature-card-body'),
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            body,
            style: text.bodyMedium!.copyWith(
              color: colors.inkMuted,
              height: 1.5,
            ),
          ),
        )
      : Padding(
          key: const Key('feature-card-teaser'),
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            body,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.bodyMedium!.copyWith(
              color: colors.inkMuted,
              height: 1.5,
            ),
          ),
        );
}

/// How it works in three crisp steps (no circular Visa badges).
class StepsSection extends StatelessWidget {
  const StepsSection({super.key});

  static const steps = [
    (AsodyaIcons.upload, 'lpStepFiles'),
    (AsodyaIcons.checkCircle, 'takeQuiz'),
    (AsodyaIcons.share, 'shareCertification'),
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ext = AsodyaThemeExtension.of(context);
    final colors = ext.colors;

    final items = [
      for (final (i, (icon, label)) in steps.indexed)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.brandPurple,
                borderRadius: AsodyaRadius.controlBorder,
              ),
              child: Text(
                '${i + 1}',
                style: text.titleMedium!.copyWith(
                  color: colors.onBrandPurple,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    AsodyaIcon(icon, size: 20, color: colors.inkMuted),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.tr(label),
                        style: text.titleMedium!.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeading(
          context.tr('howItWorks'),
          lead: context.tr('lpStepsLead'),
        ),
        const SizedBox(height: 36),
        if (isNarrow(context))
          for (final item in items) ...[item, const SizedBox(height: 20)]
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(width: 32),
                Expanded(child: items[i]),
              ],
            ],
          ),
      ],
    );
  }
}

/// MVP summary section with Spectrum 2 check icons.
class MvpSection extends StatelessWidget {
  const MvpSection({super.key, required this.actions});

  final LandingActions actions;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ext = AsodyaThemeExtension.of(context);
    final colors = ext.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeading(context.tr('mvpToday'), lead: context.tr('plansIntro')),
        const SizedBox(height: 24),
        for (final key in const [
          'bulletFree',
          'bulletMaterial',
          'bulletMultiple',
          'bulletShareable',
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: AsodyaIcon(
                    AsodyaIcons.checkCircle,
                    size: 18,
                    color: colors.brandGreen,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(context.tr(key), style: text.bodyLarge)),
              ],
            ),
          ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            OutlinedButton(
              key: const Key('mvp-plans'),
              onPressed: () => Navigator.of(context).pushNamed('/plans'),
              child: Text(context.tr('lpSeePlans')),
            ),
            TextButton(
              key: const Key('mvp-waitlist'),
              onPressed: actions.onWaitlist,
              child: Text(context.tr('valPropCtaJoinWaitlist')),
            ),
          ],
        ),
      ],
    );
  }
}

/// Trust and transparency cards using crisp [AsodyaCard] with left `0px`
/// accent stripes (`AS3.RULE.02`).
class TrustSection extends StatelessWidget {
  const TrustSection({super.key});

  static const notes = [
    (AsodyaIcons.key, 'trustTitle', 'trustBody'),
    (AsodyaIcons.lock, 'privacyTitle', 'privacyBody'),
    (AsodyaIcons.checkCircle, 'lpVerifyTitle', 'verifyBeforePublish'),
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ext = AsodyaThemeExtension.of(context);
    final colors = ext.colors;
    final accents = [colors.brandPurple, colors.brandCyan, colors.brandGreen];

    final cards = [
      for (final (i, (icon, title, body)) in notes.indexed)
        AsodyaCard(
          accentEdge: AsodyaAccentEdge.left,
          accentColor: accents[i],
          maxWidth: null,
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AsodyaIcon(icon, size: 22, color: accents[i]),
              const SizedBox(height: 12),
              Text(
                context.tr(title),
                style: text.titleMedium!.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                context.tr(body),
                style: text.bodyMedium!.copyWith(
                  color: colors.inkMuted,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeading(context.tr('trustTransparency')),
        const SizedBox(height: 28),
        if (isNarrow(context))
          for (final card in cards) ...[card, const SizedBox(height: 16)]
        else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < cards.length; i++) ...[
                  if (i > 0) const SizedBox(width: 16),
                  Expanded(child: cards[i]),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// Topic detail page (`/learn/<topic>`).
class LearnBody extends StatelessWidget {
  const LearnBody({super.key, required this.topicId, required this.onStart});

  final String topicId;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final topic = landingTopics.where((t) => t.id == topicId).firstOrNull;
    final text = Theme.of(context).textTheme;
    final ext = AsodyaThemeExtension.of(context);
    final colors = ext.colors;

    return Section(
      key: Key('learn-$topicId'),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextButton.icon(
                key: const Key('learn-back'),
                onPressed: () => Navigator.of(context).canPop()
                    ? Navigator.of(context).pop()
                    : Navigator.of(context).pushReplacementNamed('/'),
                icon: const AsodyaIcon(AsodyaIcons.arrowLeft, size: 16),
                label: Text(context.tr('lpBack')),
              ),
              const SizedBox(height: 28),
              if (topic == null)
                Text(context.tr('lpNotFound'), style: text.titleLarge)
              else ...[
                TopicComposition(topic: topic),
                const SizedBox(height: 24),
                Semantics(
                  header: true,
                  child: Text(
                    context.tr(topic.title),
                    style: text.displaySmall!.copyWith(
                      fontSize: isNarrow(context) ? 30 : 40,
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                for (final key in topic.body)
                  Padding(
                    key: Key('learn-fact-$key'),
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 3, right: 12),
                          child: AsodyaIcon(
                            AsodyaIcons.checkCircle,
                            size: 18,
                            color: colors.brandPurple,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            context.tr(key),
                            style: text.bodyLarge!.copyWith(
                              height: 1.6,
                              color: colors.inkPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                ElevatedButton(
                  key: const Key('learn-start'),
                  onPressed: onStart,
                  child: Text(context.tr('valPropCtaGetStarted')),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Drawn icon composition for one topic page using crisp Fluent 2 geometry.
class TopicComposition extends StatelessWidget {
  const TopicComposition({super.key, required this.topic});

  final LandingTopic topic;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final accent = topic.colorFor(brightness);
    final onAccent = topic.onColorFor(brightness);
    final ext = AsodyaThemeExtension.of(context);
    const spots = [Offset(150, 8), Offset(176, 74), Offset(122, 120)];

    return ExcludeSemantics(
      child: SizedBox(
        key: Key('learn-art-${topic.id}'),
        width: 220,
        height: 160,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _LinksPainter(
                  from: const Offset(48, 80),
                  to: [for (final s in spots) s + const Offset(20, 20)],
                  color: accent.withValues(alpha: .7),
                ),
              ),
            ),
            Positioned(
              left: 8,
              top: 40,
              child: Container(
                width: 76,
                height: 76,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: AsodyaRadius.cardBorder,
                ),
                child: AsodyaIcon(topic.icon, size: 34, color: onAccent),
              ),
            ),
            for (var i = 0; i < spots.length; i++)
              Positioned(
                left: spots[i].dx,
                top: spots[i].dy,
                child: Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: .16),
                    borderRadius: AsodyaRadius.controlBorder,
                    border: Border.all(color: accent, width: 1.2),
                  ),
                  child: AsodyaIcon(
                    topic.extras[i],
                    size: 18,
                    color: ext.colors.inkPrimary,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LinksPainter extends CustomPainter {
  _LinksPainter({required this.from, required this.to, required this.color});

  final Offset from;
  final List<Offset> to;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    for (final end in to) {
      final mid = Offset((from.dx + end.dx) / 2, from.dy);
      canvas.drawPath(
        Path()
          ..moveTo(from.dx, from.dy)
          ..quadraticBezierTo(mid.dx, mid.dy, end.dx, end.dy),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_LinksPainter old) => old.color != color;
}
