// The memory cards: their names, their art and the fan of three.
import 'package:flutter/material.dart';

import '../theme/motion.dart';
import '../theme/tokens.dart';

/// Catalan name of every card face, keyed by its file name (Spec 4.7).
const cardNames = <String, String>{
  'aguila': 'àguila',
  'ballena': 'balena',
  'cerdo': 'porc',
  'cuervo': 'corb',
  'elefante': 'elefant',
  'gallina': 'gallina',
  'iguana': 'iguana',
  'jirafa': 'girafa',
  'leon': 'lleó',
  'loro': 'lloro',
  'panda': 'panda',
  'pantera': 'pantera',
  'rinoceronte': 'rinoceront',
  'tiburon': 'tauró',
  'vaca': 'vaca',
  'angkor-wat': 'Angkor Wat',
  'atenas': 'Partenó',
  'aztecas': 'piràmide asteca',
  'coliseo': 'Colosseu',
  'eiffel': 'torre Eiffel',
  'esfinge': 'esfinx',
  'estatua-libertad': 'estàtua de la Llibertat',
  'jesucristo-brazil': 'Crist Redemptor',
  'meca': 'la Meca',
  'moai': 'moais',
  'muralla-china': 'Gran Muralla',
  'piramides': 'piràmides',
  'sagrada-familia': 'Sagrada Família',
  'stonehenge': 'Stonehenge',
  'taj-mahal': 'Taj Mahal',
};

/// The card backs: monuments and animals.
const cardBacks = <String>{'reverso', 'reverso-animales'};

/// Asset of a card face of [cardNames] or a back of [cardBacks] that is drawn
/// [pixels] device pixels wide. A small card takes the 118 x 162 set: the
/// 472 x 648 one, shrunk that far, looks grainy.
String cardAsset(String name, double pixels) =>
    'assets/cards/${pixels <= 130 ? 'small/' : ''}$name.webp';

/// Three cards spread like a hand, the middle one on top and raised. Silent for
/// screen readers. The design's 10 px above and below are the caller's.
///
/// The box is as wide as the cards without their tilt: 3 x ([width] - 28).
class CardFan extends StatelessWidget {
  const CardFan({super.key, required this.cards, required this.width});

  /// Three names of [cardNames], left to right.
  final List<String> cards;

  /// Width of one card.
  final double width;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: calm(context) ? Duration.zero : NsDuration.cardFan,
        curve: NsCurve.out,
        builder: (context, t, _) => CardSpread(
          cards: cards,
          width: width,
          overlap: 14,
          angle: 7 * t,
          offsets: [10 * (1 - t), 10 - 16 * t, 10 * (1 - t)],
          radius: NsRadius.memoryCard,
          shadow: const BoxShadow(
            color: Color.fromRGBO(0, 0, 0, .3),
            offset: Offset(0, 6),
            blurRadius: 18,
          ),
        ),
      );
}

/// The still picture of a fan; [CardFan] and the small game pictures use it.
class CardSpread extends StatelessWidget {
  const CardSpread({
    super.key,
    required this.cards,
    required this.width,
    required this.overlap,
    required this.angle,
    required this.offsets,
    required this.radius,
    required this.shadow,
  });

  final List<String> cards;
  final double width, overlap, angle, radius;

  /// Vertical shift of each card.
  final List<double> offsets;
  final BoxShadow shadow;

  @override
  Widget build(BuildContext context) {
    final height = width * 412 / 300;
    final pixels = width * MediaQuery.devicePixelRatioOf(context);
    return ExcludeSemantics(
      child: SizedBox(
        width: 3 * (width - 2 * overlap),
        height: height,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // The middle card is painted last: it lies on the other two.
            for (final i in const [0, 2, 1])
              Positioned(
                left: i * (width - 2 * overlap) - overlap,
                width: width,
                height: height,
                child: Transform.translate(
                  offset: Offset(0, offsets[i]),
                  child: Transform.rotate(
                    angle: (i - 1) * angle * 3.141592653589793 / 180,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(radius),
                        boxShadow: [shadow],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(radius),
                        child: Image.asset(
                          cardAsset(cards[i], pixels),
                          fit: BoxFit.cover,
                          filterQuality: FilterQuality.medium,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
