/// The welcome gift (`state/welcome_gifts.dart`): a chest that opens on the
/// hub when a new player comes back, and one button to take what is inside.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../services/audio/audio_service.dart';
import '../../state/providers.dart';
import '../../state/welcome_gifts.dart';
import '../theme/toy.dart';
import 'chest_dialog.dart';
import 'toy_kit.dart';

/// Shows [gift]. Collecting happens on the button, never on dismissal:
/// a gift taken by a stray tap outside the card is a gift nobody saw.
Future<void> showWelcomeGift(BuildContext context, WelcomeGift gift) =>
    showToyDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _GiftCard(gift: gift),
    );

class _GiftCard extends ConsumerStatefulWidget {
  final WelcomeGift gift;

  const _GiftCard({required this.gift});

  @override
  ConsumerState<_GiftCard> createState() => _GiftCardState();
}

class _GiftCardState extends ConsumerState<_GiftCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _lid = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(audioServiceProvider).ui(UiCue.chestOpen);
      if (Toy.calm(context)) {
        _lid.value = 1;
      } else {
        _lid.animateTo(1, curve: Curves.easeOutBack);
      }
    });
  }

  @override
  void dispose() {
    _lid.dispose();
    super.dispose();
  }

  Future<void> _collect() async {
    if (_busy) return;
    setState(() => _busy = true);
    await ref.read(welcomeGiftsProvider).collect(widget.gift);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final gift = widget.gift;
    final body = gift.hints > 0 && gift.tubes > 0
        ? l.giftBodyWeek
        : gift.tubes > 0
        ? l.giftBodyTube
        : l.giftBodyHint;
    final more = ref.read(welcomeGiftsProvider).hasMoreAfter(gift);

    return ToyDialogCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: AnimatedBuilder(
              animation: _lid,
              builder: (_, _) => ToyChest(size: 76, open: _lid.value),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            l.giftTitle,
            textAlign: TextAlign.center,
            style: Toy.display(26, height: 1.1),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            textAlign: TextAlign.center,
            style: Toy.ui(
              15,
              weight: FontWeight.w500,
              color: Toy.inkMuted,
              height: 1.4,
            ),
          ),
          if (more) ...[
            const SizedBox(height: 6),
            Text(
              l.giftMore,
              textAlign: TextAlign.center,
              style: Toy.ui(13, color: Toy.inkMuted),
            ),
          ],
          const SizedBox(height: 18),
          ToyButton(
            label: l.giftCollect,
            color: Toy.mint,
            textColor: Toy.ink,
            height: 52,
            radius: 16,
            shadow: 4,
            fontSize: 20,
            onPressed: _busy ? null : _collect,
          ),
        ],
      ),
    );
  }
}
