import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_background.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The landing of Certifications (certifications#53, owner design review
/// 2026-11-20): the coloured bubbles hero with the call to action (Craft),
/// a calm row of five topics with their own pages, feature cards that
/// reveal their text on hover or focus, the three steps, the MVP and the
/// trust notes, in text-led sections with generous space (Vercel).

/// The asodya.com main palette, one colour per topic (Area 25).
abstract final class AsodyaPalette {
  static const green = Color(0xFF6EFF00);
  static const purple = Color(0xFFA201FF);
  static const cyan = Color(0xFF00E5FF);
  static const orange = Color(0xFFFF9100);
  static const mint = Color(0xFF00E676);

  /// A magenta bubble hue (HSV 330, .75, 1), far from the other four.
  static const magenta = Color(0xFFFF409F);
  static const night = Color(0xFF0B0C10);
}

/// A topic of the icon row and its page.
class LandingTopic {
  const LandingTopic(
    this.id,
    this.icon,
    this.color,
    this.label,
    this.title,
    this.body,
    this.extras,
  );

  /// The page path segment: `/learn/<id>`.
  final String id;
  final IconData icon;
  final Color color;
  final String label, title;

  /// The facts of the topic page, as string keys (from the release only).
  final List<String> body;

  /// Three small icons around the main tile on the topic page.
  final List<IconData> extras;
}

const landingTopics = <LandingTopic>[
  LandingTopic(
    'sources',
    Icons.upload_file_rounded,
    AsodyaPalette.green,
    'lpSourcesLabel',
    'lpSourcesTitle',
    ['lpSources1', 'lpSources2', 'lpSources3'],
    [
      Icons.picture_as_pdf_outlined,
      Icons.audiotrack_rounded,
      Icons.movie_outlined,
    ],
  ),
  LandingTopic(
    'questions',
    Icons.fact_check_outlined,
    AsodyaPalette.purple,
    'lpQuestionsLabel',
    'lpQuestionsTitle',
    ['lpQuestions1', 'lpQuestions2', 'lpQuestions3'],
    [
      Icons.format_quote_rounded,
      Icons.functions_rounded,
      Icons.account_tree_outlined,
    ],
  ),
  LandingTopic(
    'resume',
    Icons.history_rounded,
    AsodyaPalette.cyan,
    'lpResumeLabel',
    'lpResumeTitle',
    ['lpResume1', 'lpResume2', 'lpResume3'],
    [Icons.edit_note_rounded, Icons.save_outlined, Icons.play_arrow_rounded],
  ),
  LandingTopic(
    'certificates',
    Icons.workspace_premium_outlined,
    AsodyaPalette.orange,
    'lpCertificatesLabel',
    'lpCertificatesTitle',
    ['lpCertificates1', 'lpCertificates2', 'lpCertificates3'],
    [Icons.verified_outlined, Icons.link_rounded, Icons.leaderboard_outlined],
  ),
  LandingTopic(
    'privacy',
    Icons.lock_outline_rounded,
    AsodyaPalette.magenta,
    'lpPrivacyLabel',
    'lpPrivacyTitle',
    ['lpPrivacy1', 'lpPrivacy2', 'lpPrivacy3'],
    [
      Icons.inventory_2_outlined,
      Icons.delete_outline_rounded,
      Icons.key_off_outlined,
    ],
  ),
];

/// The feature cards: icon, title and the text they reveal.
const landingCards = <(IconData, String, String)>[
  (Icons.upload_file_rounded, 'lpCardFiles', 'lpCardFilesBody'),
  (Icons.content_cut_rounded, 'lpCardPart', 'lpCardPartBody'),
  (Icons.format_quote_rounded, 'lpCardCited', 'lpCardCitedBody'),
  (Icons.functions_rounded, 'lpCardVisual', 'lpCardVisualBody'),
  (Icons.play_circle_outline_rounded, 'lpCardResume', 'lpCardResumeBody'),
  (Icons.link_rounded, 'lpCardShare', 'lpCardShareBody'),
];

const landingMaxWidth = 1200.0;

bool isNarrow(BuildContext context) => MediaQuery.sizeOf(context).width < 700;

/// What the landing buttons do. The screen gives the real browser actions;
/// tests give fakes, so this file stays free of browser-only code.
class LandingActions {
  const LandingActions({
    required this.onStart,
    required this.onWaitlist,
    this.onDownload,
    this.onBrowse,
  });

  /// Starts a new study (sign-in first without a session).
  final VoidCallback onStart;

  /// Joins the Pro waitlist (central api_for_apps route).
  final VoidCallback onWaitlist;

  final VoidCallback? onDownload;
  final VoidCallback? onBrowse;
}

/// The width-limited column of a section with its gutters. A section is the
/// page surface unless it says otherwise, so the plain sections read white
/// (dark: the darkest surface) between the tinted ones.
class Section extends StatelessWidget {
  const Section({
    super.key,
    required this.child,
    this.color,
    this.top = 96,
    this.bottom = 96,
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

/// A section heading with its short lead, at reading width.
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
              fontSize: narrow ? 28 : 36,
              fontWeight: FontWeight.w700,
              height: 1.15,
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
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      LandingHero(actions: actions),
      Section(
        key: const Key('topics-section'),
        child: Column(
          children: [
            SectionHeading(
              context.tr('lpRowTitle'),
              lead: context.tr('lpRowLead'),
              center: true,
            ),
            const SizedBox(height: 48),
            const TopicRow(),
          ],
        ),
      ),
      Section(
        key: const Key('cards-section'),
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeading(
              context.tr('whatCreate'),
              lead: context.tr('lpCardsHint'),
            ),
            const SizedBox(height: 40),
            const FeatureCardGrid(),
          ],
        ),
      ),
      const Section(key: Key('steps-section'), child: StepsSection()),
      Section(
        key: const Key('mvp-section'),
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        child: MvpSection(actions: actions),
      ),
      const Section(key: Key('trust-section'), child: TrustSection()),
      footer,
    ],
  );
}

/// How strong the page colour is at the centre of the hero scrim.
const heroScrimAlpha = .78;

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

/// Stretches a radial gradient into an oval as wide as its box.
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

/// The hero: the moving bubbles with the title, the promise and the actions
/// on them (Craft). The bubbles stay still under reduced motion.
class LandingHero extends StatelessWidget {
  const LandingHero({super.key, required this.actions});
  final LandingActions actions;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final wide = bounds.maxWidth >= 1000;
      final narrow = bounds.maxWidth < 700;
      final text = Theme.of(context).textTheme;
      final introduction = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('learnQuizCertified').toUpperCase(),
            style: text.labelLarge!.copyWith(letterSpacing: 1.5),
          ),
          const SizedBox(height: 18),
          Semantics(
            header: true,
            child: Text(
              context.tr('welcomeTitle'),
              key: const Key('hero-title'),
              style: text.displayMedium!.copyWith(
                fontSize: narrow ? 40 : 52,
                fontWeight: FontWeight.w700,
                height: 1.08,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            context.tr('lpHeroSub'),
            style: text.titleMedium!.copyWith(height: 1.5),
          ),
          if (!wide) ...[
            const SizedBox(height: 24),
            const _WorkflowPreview(compact: true),
          ],
          const SizedBox(height: 28),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              FilledButton(
                key: const Key('hero-start'),
                onPressed: actions.onStart,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 18,
                  ),
                ),
                child: Text(context.tr('valPropCtaGetStarted')),
              ),
              if (actions.onBrowse != null)
                OutlinedButton(
                  key: const Key('hero-browse'),
                  onPressed: actions.onBrowse,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.surface,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 18,
                    ),
                  ),
                  child: Text(context.tr('workspaceBrowseQuizzes')),
                ),
            ],
          ),
          if (actions.onDownload != null) ...[
            const SizedBox(height: 16),
            TextButton.icon(
              key: const Key('hero-downloads'),
              onPressed: actions.onDownload,
              icon: const Icon(Icons.download_outlined),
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
                      const SizedBox(width: 56),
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

/// A factual workflow diagram, not invented app data or a staged live result.
class _WorkflowPreview extends StatelessWidget {
  const _WorkflowPreview({this.compact = false});
  final bool compact;
  static const steps = [
    (Icons.description_outlined, 'landingFlowSources', 'landingPrepareBody'),
    (Icons.fact_check_outlined, 'landingFlowAssessment', 'landingAssessBody'),
    (Icons.insights_outlined, 'landingFlowResults', 'landingReviewBody'),
  ];
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (compact) {
      return Container(
        key: const Key('hero-workflow'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: scheme.outlineVariant),
        ),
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
                      Icon(step.$1, color: scheme.primary, size: 24),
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
    return Container(
      key: const Key('hero-workflow'),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('landingWorkflowTitle'),
            style: Theme.of(
              context,
            ).textTheme.titleLarge!.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 24),
          for (var i = 0; i < steps.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(steps[i].$1, color: scheme.onPrimaryContainer),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr(steps[i].$2),
                        style: Theme.of(context).textTheme.titleMedium!
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        context.tr(steps[i].$3),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (i < steps.length - 1)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                child: Icon(Icons.arrow_downward, size: 18),
              ),
          ],
        ],
      ),
    );
  }
}

/// The visible state of an interactive element, for tests and styling.
enum Interaction { rest, hover, focus, pressed }

/// Pointer, keyboard and press handling with a hand cursor; Enter and Space
/// activate. Focus marks show in keyboard mode only (focus-visible).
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

/// The row of five topics. Each has its own colour; hover grows its tile
/// and fills it with the colour; focus shows a ring; each opens its page.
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
    final scheme = Theme.of(context).colorScheme;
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
                      ? 1.08
                      : 1,
                  child: AnimatedContainer(
                    key: Key('topic-tile-${topic.id}'),
                    duration: _motion(context, 160),
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: active
                          ? topic.color
                          : topic.color.withValues(alpha: .22),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: state == Interaction.focus
                            ? scheme.onSurface
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: Icon(
                      topic.icon,
                      size: 34,
                      color: active ? AsodyaPalette.night : scheme.onSurface,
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

/// Feature cards (Craft "How people use", with features): the icon and the
/// title rest; hover or focus reveals the text. On a narrow touch screen,
/// which has no hover, the text always shows.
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

  final IconData icon;
  final String title, body;
  final bool alwaysOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Semantics(
      label: title,
      hint: body,
      child: InteractiveRegion(
        // Focusable for keyboard readers; there is nothing to open.
        onTap: () {},
        builder: (context, state) {
          final open = alwaysOpen || state != Interaction.rest;
          return AnimatedContainer(
            key: const Key('feature-card-surface'),
            duration: _motion(context, 180),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: state == Interaction.pressed
                  ? scheme.surfaceContainerHigh
                  : scheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: state == Interaction.focus
                    ? scheme.primary
                    : open && !alwaysOpen
                    ? scheme.outline
                    : scheme.outlineVariant,
                width: state == Interaction.focus ? 2 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 28, color: scheme.primary),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: text.titleLarge!.copyWith(fontWeight: FontWeight.w700),
                ),
                // AnimatedSize with a zero duration re-lays itself out, so
                // reduced motion shows the result without it.
                if (MediaQuery.of(context).disableAnimations)
                  open
                      ? Padding(
                          key: const Key('feature-card-body'),
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            body,
                            style: text.bodyMedium!.copyWith(
                              color: scheme.onSurfaceVariant,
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
                              color: scheme.onSurfaceVariant,
                              height: 1.5,
                            ),
                          ),
                        ),
                if (!MediaQuery.of(context).disableAnimations)
                  AnimatedSize(
                    duration: _motion(context, 180),
                    alignment: Alignment.topCenter,
                    child: open
                        ? Padding(
                            key: const Key('feature-card-body'),
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(
                              body,
                              style: text.bodyMedium!.copyWith(
                                color: scheme.onSurfaceVariant,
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
                                color: scheme.onSurfaceVariant,
                                height: 1.5,
                              ),
                            ),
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

/// How it works in three steps.
class StepsSection extends StatelessWidget {
  const StepsSection({super.key});

  static const steps = [
    (Icons.upload_file_rounded, 'lpStepFiles'),
    (Icons.quiz_outlined, 'takeQuiz'),
    (Icons.ios_share_rounded, 'shareCertification'),
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final items = [
      for (final (i, (icon, label)) in steps.indexed)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.primary,
                shape: BoxShape.circle,
              ),
              child: Text(
                '${i + 1}',
                style: text.titleMedium!.copyWith(
                  color: scheme.onPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Icon(icon, size: 22, color: scheme.onSurfaceVariant),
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
        const SizedBox(height: 40),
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

/// The MVP today: what is free now, with the plans and the waitlist.
class MvpSection extends StatelessWidget {
  const MvpSection({super.key, required this.actions});

  final LandingActions actions;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeading(context.tr('mvpToday'), lead: context.tr('plansIntro')),
        const SizedBox(height: 28),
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
                Icon(
                  Icons.check_circle_rounded,
                  size: 22,
                  color: scheme.primary,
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

/// Trust and transparency in three short text cards.
class TrustSection extends StatelessWidget {
  const TrustSection({super.key});

  static const notes = [
    (Icons.key_off_outlined, 'trustTitle', 'trustBody'),
    (Icons.lock_outline_rounded, 'privacyTitle', 'privacyBody'),
    (Icons.fact_check_outlined, 'lpVerifyTitle', 'verifyBeforePublish'),
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final cards = [
      for (final (icon, title, body) in notes)
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 26, color: scheme.primary),
              const SizedBox(height: 14),
              Text(
                context.tr(title),
                style: text.titleMedium!.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                context.tr(body),
                style: text.bodyMedium!.copyWith(
                  color: scheme.onSurfaceVariant,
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
        const SizedBox(height: 32),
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

/// The page of one topic of the icon row (`/learn/<topic>`): complementary
/// information that the top bar does not hold.
class LearnBody extends StatelessWidget {
  const LearnBody({super.key, required this.topicId, required this.onStart});

  final String topicId;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final topic = landingTopics.where((t) => t.id == topicId).firstOrNull;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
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
                icon: const Icon(Icons.arrow_back_rounded, size: 18),
                label: Text(context.tr('lpBack')),
              ),
              const SizedBox(height: 32),
              if (topic == null)
                Text(context.tr('lpNotFound'), style: text.titleLarge)
              else ...[
                TopicComposition(topic: topic),
                const SizedBox(height: 28),
                Semantics(
                  header: true,
                  child: Text(
                    context.tr(topic.title),
                    style: text.displaySmall!.copyWith(
                      fontSize: isNarrow(context) ? 32 : 44,
                      fontWeight: FontWeight.w700,
                      height: 1.12,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                // The facts of the release, one per row with a check mark.
                for (final key in topic.body)
                  Padding(
                    key: Key('learn-fact-$key'),
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 3, right: 12),
                          child: Icon(
                            Icons.check_circle_rounded,
                            size: 20,
                            color: scheme.primary,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            context.tr(key),
                            style: text.bodyLarge!.copyWith(
                              height: 1.6,
                              color: scheme.onSurface,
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

/// The drawn icon composition of a topic page: the topic tile in its own
/// colour with three small related icons around it, in tinted circles and
/// joined by thin lines. Icons and shapes only, no photo.
class TopicComposition extends StatelessWidget {
  const TopicComposition({super.key, required this.topic});

  final LandingTopic topic;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
                  color: topic.color.withValues(alpha: .7),
                ),
              ),
            ),
            Positioned(
              left: 8,
              top: 40,
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: topic.color,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Icon(topic.icon, size: 38, color: AsodyaPalette.night),
              ),
            ),
            for (var i = 0; i < spots.length; i++)
              Positioned(
                left: spots[i].dx,
                top: spots[i].dy,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: topic.color.withValues(alpha: .22),
                    shape: BoxShape.circle,
                    border: Border.all(color: topic.color, width: 1.5),
                  ),
                  child: Icon(
                    topic.extras[i],
                    size: 20,
                    color: scheme.onSurface,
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
