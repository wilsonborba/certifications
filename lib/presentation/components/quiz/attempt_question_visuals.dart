import 'dart:async';
import 'dart:math' as math;
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/domain/models/attempt_visual.dart';
import 'package:certifications/domain/services/attempt_visual_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'reference_image_url.dart';

/// One authenticated immutable reference at a time, so 64 attachments do not
/// trigger 64 simultaneous downloads/decodes on a phone or a results page.
class AttemptQuestionVisuals extends StatefulWidget {
  const AttemptQuestionVisuals({
    super.key,
    required this.attemptId,
    required this.questionVersionId,
    required this.visuals,
    required this.service,
    required this.returnPath,
  });
  final String attemptId, questionVersionId, returnPath;
  final List<AttemptVisualReference> visuals;
  final AttemptVisualService service;
  @override
  State<AttemptQuestionVisuals> createState() => _AttemptQuestionVisualsState();
}

class _AttemptQuestionVisualsState extends State<AttemptQuestionVisuals> {
  int _index = 0;
  Completer<void>? _cancel;
  late Future<AttemptVisualData?> _future;
  final Set<ImageProvider> _providers = {};
  final Map<bool, String> _webUrls = {};

  @override
  void initState() {
    super.initState();
    _begin();
  }

  void _evict() {
    for (final provider in _providers) {
      unawaited(provider.evict());
    }
    _providers.clear();
    for (final url in _webUrls.values) {
      revokeReferenceImageUrl(url);
    }
    _webUrls.clear();
  }

  void _begin() {
    if (_cancel?.isCompleted == false) _cancel!.complete();
    _evict();
    _cancel = Completer<void>();
    _future = widget.visuals.isEmpty
        ? Future.value()
        : widget.service.load(
            attemptId: widget.attemptId,
            questionVersionId: widget.questionVersionId,
            visual: widget.visuals[_index],
            cancel: _cancel!.future,
          );
  }

  @override
  void didUpdateWidget(covariant AttemptQuestionVisuals oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changed =
        oldWidget.attemptId != widget.attemptId ||
        oldWidget.questionVersionId != widget.questionVersionId ||
        oldWidget.visuals.length != widget.visuals.length ||
        List.generate(
          widget.visuals.length,
          (i) =>
              oldWidget.visuals.length <= i ||
              oldWidget.visuals[i].id != widget.visuals[i].id,
        ).contains(true);
    if (changed) {
      _index = 0;
      _begin();
    }
  }

  @override
  void dispose() {
    if (_cancel?.isCompleted == false) _cancel!.complete();
    _evict();
    super.dispose();
  }

  ImageProvider _provider(AttemptVisualData data, {int? width}) {
    final provider = ResizeImage.resizeIfNeeded(
      width,
      null,
      MemoryImage(data.bytes),
    );
    _providers.add(provider);
    return provider;
  }

  Widget _imageError(BuildContext context, Object error, StackTrace? stack) =>
      Column(
        children: [
          Text(context.tr('attemptVisualUnavailable')),
          TextButton(
            onPressed: () => setState(_begin),
            child: Text(context.tr('retry')),
          ),
        ],
      );

  Widget _displayImage(
    AttemptVisualData data,
    String caption, {
    int? width,
    bool expanded = false,
  }) {
    if (kIsWeb) {
      final url = _webUrls.putIfAbsent(
        expanded,
        () => createReferenceImageUrl(data.bytes),
      );
      // CanvasKit can decode this PNG successfully yet paint no pixels in
      // Firefox's software path. Use the browser image surface, as the brand
      // already does, without sending credentials or requests to another URL.
      final image = Image.network(
        url,
        webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
        fit: BoxFit.contain,
        semanticLabel: caption,
        errorBuilder: _imageError,
      );
      _providers.add(image.image);
      return image;
    }
    return Image(
      image: _provider(data, width: width),
      fit: BoxFit.contain,
      semanticLabel: caption,
      errorBuilder: _imageError,
    );
  }

  void _zoom(AttemptVisualData data, String caption) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: SizedBox(
          width: MediaQuery.sizeOf(ctx).width * .9,
          height: MediaQuery.sizeOf(ctx).height * .85,
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(caption),
                    ),
                  ),
                  IconButton(
                    tooltip: context.tr('close'),
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Expanded(
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: Center(
                    child: _displayImage(data, caption, expanded: true),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.visuals.isEmpty) return const SizedBox.shrink();
    final caption = context.trParams('attemptVisualPosition', {
      'current': '${_index + 1}',
      'total': '${widget.visuals.length}',
    });
    return Card.outlined(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    caption,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                if (widget.visuals.length > 1) ...[
                  IconButton(
                    tooltip: context.tr('attemptVisualPrevious'),
                    onPressed: _index == 0
                        ? null
                        : () => setState(() {
                            _index--;
                            _begin();
                          }),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  IconButton(
                    tooltip: context.tr('attemptVisualNext'),
                    onPressed: _index + 1 == widget.visuals.length
                        ? null
                        : () => setState(() {
                            _index++;
                            _begin();
                          }),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ],
            ),
            FutureBuilder<AttemptVisualData?>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        CircularProgressIndicator(
                          semanticsLabel: context.tr('attemptVisualLoading'),
                        ),
                        const SizedBox(height: 8),
                        Text(context.tr('attemptVisualLoading')),
                      ],
                    ),
                  );
                }
                final data = snapshot.data;
                if (snapshot.hasError || data == null) {
                  final signIn =
                      snapshot.error is AttemptVisualException &&
                      (snapshot.error as AttemptVisualException).statusCode ==
                          401;
                  return Column(
                    children: [
                      Text(
                        context.tr(
                          signIn
                              ? 'workspaceSignInBody'
                              : 'attemptVisualUnavailable',
                        ),
                      ),
                      TextButton(
                        onPressed: signIn
                            ? () => NavigationService.requireSignIn(
                                widget.returnPath,
                              )
                            : () => setState(_begin),
                        child: Text(context.tr(signIn ? 'signIn' : 'retry')),
                      ),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final cacheWidth = math.min(
                          data.width,
                          (constraints.maxWidth *
                                  MediaQuery.devicePixelRatioOf(context))
                              .ceil()
                              .clamp(1, 4096)
                              .toInt(),
                        );
                        final height = math.min(
                          math.min(
                            520.0,
                            MediaQuery.sizeOf(context).height * .55,
                          ),
                          constraints.maxWidth * data.height / data.width,
                        );
                        return SizedBox(
                          height: height,
                          child: _displayImage(
                            data,
                            caption,
                            width: cacheWidth,
                          ),
                        );
                      },
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => _zoom(data, caption),
                        icon: const Icon(Icons.zoom_in),
                        label: Text(context.tr('attemptVisualEnlarge')),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
