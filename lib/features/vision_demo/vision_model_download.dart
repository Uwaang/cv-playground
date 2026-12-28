import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_app/features/vision_demo/vision_model_store_native.dart'
    if (dart.library.js_interop) 'vision_model_store_web.dart'
    as store;
import 'package:flutter_app/features/vision_demo/vision_models.dart';

/// Shows size, license and source of a model and downloads it on request.
class VisionModelDownload extends StatefulWidget {
  const VisionModelDownload({
    required this.model,
    required this.enabled,
    required this.onChanged,
    super.key,
  });

  final DownloadableModel model;
  final bool enabled;

  /// Called with the local path, or null after the model was deleted.
  final ValueChanged<String?> onChanged;

  @override
  State<VisionModelDownload> createState() => _VisionModelDownloadState();
}

class _VisionModelDownloadState extends State<VisionModelDownload> {
  bool _ready = false;
  double? _progress;
  bool _cancelled = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_find());
  }

  Future<void> _find() async {
    try {
      final path = await store.findDownloadedModel(widget.model);
      if (!mounted || path == null) return;
      setState(() => _ready = true);
      widget.onChanged(path);
    } on Object catch (error) {
      if (mounted) setState(() => _error = 'Model storage is unavailable: $error');
    }
  }

  Future<void> _download() async {
    _cancelled = false;
    setState(() {
      _progress = 0;
      _error = null;
    });
    try {
      final path = await store.downloadModel(
        widget.model,
        isCancelled: () => _cancelled || !mounted,
        onProgress: (value) {
          final shown = _progress ?? 0;
          if (mounted && (value - shown >= 0.01 || value >= 1)) setState(() => _progress = value);
        },
      );
      if (!mounted) return;
      setState(() => _ready = true);
      widget.onChanged(path);
    } on ModelDownloadCancelled {
      // The user asked for this; there is nothing to report.
    } on Object catch (error) {
      if (mounted) setState(() => _error = 'Model download failed: $error');
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  Future<void> _delete() async {
    widget.onChanged(null);
    setState(() => _ready = false);
    try {
      await store.deleteDownloadedModel(widget.model);
    } on Object catch (error) {
      if (mounted) setState(() => _error = 'Could not delete the model: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final model = widget.model;
    final progress = _progress;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (_ready) ...[
              const Icon(Icons.check_circle_outline),
              Text(model.name),
              TextButton(
                onPressed: widget.enabled ? _delete : null,
                child: const Text('Delete model'),
              ),
            ] else if (progress != null) ...[
              SizedBox(width: 160, child: LinearProgressIndicator(value: progress)),
              Text('${(progress * 100).floor()}%'),
              TextButton(
                onPressed: () => _cancelled = true,
                child: const Text('Cancel'),
              ),
            ] else
              OutlinedButton.icon(
                onPressed: widget.enabled ? _download : null,
                icon: const Icon(Icons.download),
                label: Text('Download model (${model.sizeLabel})'),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${model.name} · ${model.license} · ${model.source}. '
          'Images are processed on this device and are not uploaded.',
          style: theme.textTheme.bodySmall,
        ),
        if (_error != null) Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
      ],
    );
  }
}

/// Chooses the CPU runtime for models that both runtimes can load.
class VisionRuntimeSelector extends StatelessWidget {
  const VisionRuntimeSelector({
    required this.value,
    required this.onChanged,
    super.key,
  });

  final VisionRuntime value;
  final ValueChanged<VisionRuntime>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: SegmentedButton<VisionRuntime>(
        segments: [
          for (final runtime in VisionRuntime.values) ButtonSegment(value: runtime, label: Text(runtime.label)),
        ],
        selected: {value},
        onSelectionChanged: onChanged == null ? null : (selection) => onChanged!(selection.single),
      ),
    );
  }
}
