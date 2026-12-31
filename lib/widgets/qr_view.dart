// The box with a QR code, coloured in the app (D327-328, D460, D560).
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../domain/contrast.dart';
import '../theme/tokens.dart';

class QrView extends StatelessWidget {
  const QrView({
    super.key,
    required this.data,
    required this.label,
    this.fill = qrDefaultFill,
    this.back = qrDefaultBack,
    this.padding = 28,
  });

  /// A `data:image/...` address of the code in black on white, PNG or SVG.
  /// Nothing is ever loaded from the network.
  final String data;

  /// Name of the picture for screen readers.
  final String label;
  final Color fill, back;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final image = UriData.parse(data);
    final bytes = image.contentAsBytes();
    return Semantics(
      container: true,
      image: true,
      label: label,
      child: ExcludeSemantics(
        child: Container(
          padding: EdgeInsets.all(padding),
          decoration: BoxDecoration(
            color: back,
            border: Border.all(color: NsColors.of(context).line),
            borderRadius: BorderRadius.circular(NsRadius.l),
          ),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: AspectRatio(
                aspectRatio: 1,
                child: ColorFiltered(
                  colorFilter: ColorFilter.matrix(qrColourMatrix(fill, back)),
                  child: image.mimeType.contains('svg')
                      ? SvgPicture.memory(bytes, fit: BoxFit.fill)
                      : Image.memory(bytes,
                          fit: BoxFit.fill, filterQuality: FilterQuality.none),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
