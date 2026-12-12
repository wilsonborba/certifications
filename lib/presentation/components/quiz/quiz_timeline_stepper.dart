import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/domain/models/quiz_wizard_data.dart';
import 'package:flutter/material.dart';

class QuizTimelineStepper extends StatelessWidget {
  const QuizTimelineStepper({
    super.key,
    required this.wizardData,
    required this.isDesktop,
  });

  final QuizWizardData wizardData;
  final bool isDesktop;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Short labels for the compact stepper badge; the full descriptive
    // title (context.tr('step1Title') etc.) is shown once already, as the
    // step content's own heading below.
    final steps = [
      context.tr('step1ShortLabel'),
      context.tr('step2ShortLabel'),
      context.tr('step3ShortLabel'),
      context.tr('step4ShortLabel'),
    ];

    return Container(
      padding: EdgeInsets.all(isDesktop ? 16 : 12),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.3)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Labels remain readable at narrow widths and enlarged text. Reset
          // gets its own line rather than squeezing the stage badges to zero.
          final wrapped =
              !isDesktop ||
              constraints.maxWidth < 680 ||
              MediaQuery.textScalerOf(context).scale(1) > 1.3;
          Widget step(int index) {
            final completed = wizardData.currentStep > index;
            final active = wizardData.currentStep == index;
            final enabled = index <= wizardData.currentStep + 1;
            return Semantics(
              selected: active,
              child: InkWell(
                onTap: enabled ? () => wizardData.setStep(index) : null,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: active
                        ? scheme.primary.withValues(alpha: 0.15)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: active ? scheme.primary : scheme.outlineVariant,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: active
                              ? scheme.primary
                              : scheme.surfaceContainerHighest,
                        ),
                        child: Center(
                          child: completed
                              ? Icon(
                                  Icons.check,
                                  size: 16,
                                  color: scheme.primary,
                                )
                              : FittedBox(
                                  child: Text(
                                    '${index + 1}',
                                    style: TextStyle(
                                      color: active
                                          ? scheme.onPrimary
                                          : scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          steps[index],
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                fontWeight: active
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                color: active
                                    ? scheme.primary
                                    : scheme.onSurface,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          if (wrapped) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var index = 0; index < steps.length; index++)
                      SizedBox(
                        width: (constraints.maxWidth - 8) / 2,
                        child: step(index),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: _ResetButton(
                    isDesktop: true,
                    onConfirmedReset: wizardData.reset,
                  ),
                ),
              ],
            );
          }
          return Row(
            children: [
              for (var index = 0; index < steps.length; index++) ...[
                if (index > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: SizedBox(
                      width: 12,
                      child: Divider(color: scheme.outlineVariant),
                    ),
                  ),
                Expanded(child: step(index)),
              ],
              const SizedBox(width: 12),
              _ResetButton(isDesktop: true, onConfirmedReset: wizardData.reset),
            ],
          );
        },
      ),
    );
  }
}

/// Destructive "start over" control. Rendered as a clearly labeled button
/// (not a bare icon someone could miss) with a confirm dialog before it
/// actually clears the wizard back to Step 1, since the action cannot be
/// undone.
class _ResetButton extends StatelessWidget {
  const _ResetButton({required this.isDesktop, required this.onConfirmedReset});

  final bool isDesktop;
  final VoidCallback onConfirmedReset;

  Future<void> _confirmReset(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('resetWizard')),
        content: Text(ctx.tr('resetWizardConfirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(ctx.tr('cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.tr('resetWizard')),
          ),
        ],
      ),
    );
    if (confirmed == true) onConfirmedReset();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return OutlinedButton.icon(
      onPressed: () => _confirmReset(context),
      icon: const Icon(Icons.rotate_left, size: 18),
      label: isDesktop
          ? Text(context.tr('resetWizard'))
          : const SizedBox.shrink(),
      style: OutlinedButton.styleFrom(
        foregroundColor: scheme.error,
        side: BorderSide(color: scheme.error.withValues(alpha: 0.5)),
        padding: EdgeInsets.symmetric(
          horizontal: isDesktop ? 14 : 10,
          vertical: 10,
        ),
      ),
    );
  }
}
