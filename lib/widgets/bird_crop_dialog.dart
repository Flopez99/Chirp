import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Selects normalized coordinates on the displayed, EXIF-oriented image.
/// The server crops the original bytes, so no detail is lost in the preview.
class BirdCropDialog extends StatefulWidget {
  final Uint8List image;
  const BirdCropDialog({super.key, required this.image});

  @override
  State<BirdCropDialog> createState() => _BirdCropDialogState();
}

class _BirdCropDialogState extends State<BirdCropDialog> {
  double? _aspectRatio;
  bool _failed = false;
  Offset? _start;
  Rect? _selection;

  @override
  void initState() {
    super.initState();
    _readSize();
  }

  Future<void> _readSize() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.image);
      try {
        final frame = await codec.getNextFrame();
        final ratio = frame.image.width / frame.image.height;
        frame.image.dispose();
        if (mounted) setState(() => _aspectRatio = ratio);
      } finally {
        codec.dispose();
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Offset _normalized(Offset point, Size size) => Offset(
    (point.dx / size.width).clamp(0.0, 1.0),
    (point.dy / size.height).clamp(0.0, 1.0),
  );

  @override
  Widget build(BuildContext context) {
    final valid =
        _selection != null &&
        _selection!.width >= 0.01 &&
        _selection!.height >= 0.01;
    return AlertDialog(
      title: const Text('Select the bird'),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Drag a box around the whole bird, leaving a little space around it.',
            ),
            const SizedBox(height: 12),
            if (_failed)
              const Text('Could not preview this photo. Try another image.')
            else if (_aspectRatio == null)
              const CircularProgressIndicator()
            else
              Flexible(
                child: AspectRatio(
                  aspectRatio: _aspectRatio!,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final size = constraints.biggest;
                      final rect = _selection;
                      return GestureDetector(
                        key: const ValueKey('bird-crop-area'),
                        behavior: HitTestBehavior.opaque,
                        onPanStart:
                            (event) => setState(() {
                              _start = _normalized(event.localPosition, size);
                              _selection = null;
                            }),
                        onPanUpdate:
                            (event) => setState(() {
                              _selection = Rect.fromPoints(
                                _start!,
                                _normalized(event.localPosition, size),
                              );
                            }),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.memory(widget.image, fit: BoxFit.fill),
                            if (rect != null)
                              Positioned(
                                left: rect.left * size.width,
                                top: rect.top * size.height,
                                width: rect.width * size.width,
                                height: rect.height * size.height,
                                child: IgnorePointer(
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.12,
                                      ),
                                      border: Border.all(
                                        color: Colors.yellow,
                                        width: 3,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: valid ? () => Navigator.pop(context, _selection) : null,
          child: const Text('Use selection'),
        ),
      ],
    );
  }
}
