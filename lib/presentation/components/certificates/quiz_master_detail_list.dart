import 'package:asodya_ui/asodya_ui.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/domain/models/quiz.dart';
import 'package:certifications/presentation/components/premium_hover_card.dart';
import 'package:flutter/material.dart';

/// Master/detail list of completed quizzes using Asodya v3 crisp surfaces,
/// Spectrum 2 icons, asymmetric `0px` selected accent stripe, and Cyber 3D
/// empty state when empty.
class QuizMasterDetailList extends StatefulWidget {
  const QuizMasterDetailList({
    super.key,
    required this.quizzes,
    required this.detailBuilder,
    required this.emptyIcon,
    required this.emptyMessage,
    this.isDesktop = false,
    this.listExtent = 320,
    this.maxListHeight,
  });

  final List<Quiz> quizzes;
  final Widget Function(BuildContext context, Quiz quiz) detailBuilder;
  final IconData emptyIcon;
  final String emptyMessage;
  final bool isDesktop;
  final double listExtent;
  final double? maxListHeight;

  @override
  State<QuizMasterDetailList> createState() => _QuizMasterDetailListState();
}

class _QuizMasterDetailListState extends State<QuizMasterDetailList> {
  Quiz? _selected;

  @override
  void didUpdateWidget(covariant QuizMasterDetailList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selected != null && !widget.quizzes.any((q) => q.id == _selected!.id)) {
      _selected = widget.quizzes.isEmpty ? null : widget.quizzes.first;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.quizzes.isEmpty) {
      return AsodyaEmptyState(
        state: AsodyaVisualState.welcome,
        title: widget.emptyMessage,
        size: AsodyaStateSize.compact,
        padding: const EdgeInsets.symmetric(vertical: 20),
      );
    }

    final selected = _selected ?? widget.quizzes.first;
    final isScrollable = widget.maxListHeight != null;

    final list = ListView.separated(
      shrinkWrap: !isScrollable,
      physics: isScrollable
          ? const AlwaysScrollableScrollPhysics()
          : const NeverScrollableScrollPhysics(),
      itemCount: widget.quizzes.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final quiz = widget.quizzes[index];
        final isSelected = quiz.id == selected.id;
        return _QuizListRow(
          quiz: quiz,
          selected: isSelected,
          onTap: () => setState(() => _selected = quiz),
        );
      },
    );

    final wrappedList = isScrollable
        ? ConstrainedBox(
            constraints: BoxConstraints(maxHeight: widget.maxListHeight!),
            child: Scrollbar(thumbVisibility: true, child: list),
          )
        : list;

    final detail = AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: KeyedSubtree(
        key: ValueKey(selected.id),
        child: widget.detailBuilder(context, selected),
      ),
    );

    if (widget.isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: widget.listExtent, child: wrappedList),
          const SizedBox(width: 20),
          Expanded(child: detail),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        wrappedList,
        const Divider(height: 28),
        detail,
      ],
    );
  }
}

class _QuizListRow extends StatelessWidget {
  const _QuizListRow({
    required this.quiz,
    required this.selected,
    required this.onTap,
  });

  final Quiz quiz;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AsodyaThemeExtension.of(context).colors;
    final isPublic = quiz.visibility == QuizVisibility.public;

    return PremiumHoverCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderRadius: AsodyaRadius.card,
      selected: selected,
      onTap: onTap,
      child: Row(
        children: [
          AsodyaIcon(
            isPublic ? AsodyaIcons.globe : AsodyaIcons.lock,
            size: 16,
            color: selected ? colors.brandPurple : colors.inkMuted,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              quiz.title.isEmpty ? quiz.id : quiz.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          if (selected)
            AsodyaIcon(
              AsodyaIcons.chevronRight,
              size: 16,
              color: colors.brandPurple,
            ),
        ],
      ),
    );
  }
}

/// Default detail content for one completed quiz.
Widget buildQuizStatDetail(BuildContext context, Quiz quiz) {
  final colors = AsodyaThemeExtension.of(context).colors;
  final isPublic = quiz.visibility == QuizVisibility.public;

  return Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: colors.surfaceL2,
      borderRadius: AsodyaRadius.cardBorder,
      border: Border.all(color: colors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          quiz.title.isEmpty ? quiz.id : quiz.title,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 18,
          runSpacing: 12,
          children: [
            _StatField(
              icon: AsodyaIcons.calendar,
              label: context.tr('completedOnLabel'),
              value: quiz.createdAt.isEmpty
                  ? '-'
                  : quiz.createdAt.split('T').first,
            ),
            _StatField(
              icon: AsodyaIcons.note,
              label: context.tr('question'),
              value: '${quiz.totalQuestions}',
            ),
            _StatField(
              icon: AsodyaIcons.users,
              label: context.tr('totalAttemptsLabel'),
              value: '${quiz.totalAttempts}',
            ),
            _StatField(
              icon: isPublic ? AsodyaIcons.globe : AsodyaIcons.lock,
              label: context.tr('visibilityLabel'),
              value: isPublic
                  ? context.tr('visibilityPublic')
                  : context.tr('visibilityPrivate'),
            ),
          ],
        ),
      ],
    ),
  );
}

class _StatField extends StatelessWidget {
  const _StatField({
    required this.icon,
    required this.label,
    required this.value,
  });

  final AsodyaIconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = AsodyaThemeExtension.of(context).colors;
    return SizedBox(
      width: 150,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AsodyaIcon(icon, size: 16, color: colors.brandPurple),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  label,
                  style: Theme.of(
                    context,
                  ).textTheme.labelSmall?.copyWith(color: colors.inkMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
