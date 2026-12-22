/// The card that marks the end of a world, shown once, the first time its
/// last level is cleared. The win screen already celebrates the LEVEL; this
/// is the moment to show what the whole world added up to, and where the
/// player goes next.
library;

import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../format.dart';
import '../theme/toy.dart';
import 'toy_kit.dart';

Future<void> showWorldComplete(
  BuildContext context, {
  required String worldName,
  required int levels,
  required int stars,
  required int perfect,
  String? nextWorldName,
}) => showToyDialog<void>(
  context: context,
  builder: (context) {
    final l = context.l10n;
    final body = Toy.ui(15, weight: FontWeight.w600, height: 1.35);
    return ToyDialogCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: ToySticker.text(
              upperIn(l, l.playWorldDoneTitle),
              color: Toy.yellow,
              size: 20,
              angle: -4,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            l.playWorldDoneLevels(worldName, levels),
            textAlign: TextAlign.center,
            style: Toy.display(22, height: 1.15),
          ),
          const SizedBox(height: 12),
          Center(child: ToyStars(earned: 3, size: 26, spacing: 3)),
          const SizedBox(height: 10),
          Text(
            l.playWorldDoneStars(stars, levels * 3),
            textAlign: TextAlign.center,
            style: body,
          ),
          Text(
            l.playWorldDonePerfect(perfect),
            textAlign: TextAlign.center,
            style: body.copyWith(color: Toy.inkMuted),
          ),
          if (nextWorldName != null) ...[
            const SizedBox(height: 10),
            Text(
              l.playWorldDoneNext(nextWorldName),
              textAlign: TextAlign.center,
              style: body,
            ),
          ],
          const SizedBox(height: 18),
          ToyButton(
            label: l.playWorldDoneGo,
            color: Toy.tomato,
            textColor: Colors.white,
            height: 52,
            radius: 16,
            shadow: 4,
            fontSize: 20,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  },
);
