import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

/// Live/autocomplete-as-you-type search field styled with crisp Asodya v3
/// `6px` control corners and Spectrum 2 icons.
class LiveSearchField extends StatefulWidget {
  const LiveSearchField({
    super.key,
    required this.hintText,
    required this.onChanged,
    this.controller,
    this.onSubmitted,
    this.fieldKey,
    this.clearButtonKey,
    this.clearTooltip,
    this.textInputAction,
  });

  final String hintText;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;
  final ValueChanged<String>? onSubmitted;
  final Key? fieldKey;
  final Key? clearButtonKey;
  final String? clearTooltip;
  final TextInputAction? textInputAction;

  @override
  State<LiveSearchField> createState() => _LiveSearchFieldState();
}

class _LiveSearchFieldState extends State<LiveSearchField> {
  TextEditingController? _ownedController;

  TextEditingController get _controller =>
      widget.controller ?? (_ownedController ??= TextEditingController());

  @override
  void dispose() {
    _ownedController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AsodyaThemeExtension.of(context).colors;

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _controller,
      builder: (context, value, _) {
        return TextField(
          key: widget.fieldKey,
          controller: _controller,
          onChanged: widget.onChanged,
          onSubmitted: widget.onSubmitted,
          textInputAction: widget.textInputAction,
          decoration: InputDecoration(
            hintText: widget.hintText,
            prefixIcon: Padding(
              padding: const EdgeInsets.all(12),
              child: AsodyaIcon(
                AsodyaIcons.search,
                size: 18,
                color: colors.inkMuted,
              ),
            ),
            suffixIcon: value.text.isEmpty
                ? null
                : IconButton(
                    key: widget.clearButtonKey,
                    tooltip: widget.clearTooltip,
                    icon: const AsodyaIcon(AsodyaIcons.close, size: 16),
                    onPressed: () {
                      _controller.clear();
                      widget.onChanged('');
                    },
                  ),
            filled: true,
            fillColor: colors.surfaceL1,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: AsodyaRadius.controlBorder,
              borderSide: BorderSide(color: colors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: AsodyaRadius.controlBorder,
              borderSide: BorderSide(color: colors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: AsodyaRadius.controlBorder,
              borderSide: BorderSide(color: colors.focusRing, width: 2),
            ),
          ),
        );
      },
    );
  }
}
