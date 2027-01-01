import 'package:flutter/material.dart';

import '../../deck/deck.dart';
import '../../design/app_list_row.dart';
import '../../design/mascot.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'model.dart';

/// A public deck on a row, laid out as [DeckRow]: its cover painted whole,
/// its name over who made it and how many cards it holds, and how many people
/// use it at the end, or under them at a large text size. [showOwner] is false
/// where the screen has said who made every deck.
class PublicDeckRow extends StatelessWidget {
  const PublicDeckRow({
    super.key,
    required this.deck,
    required this.onOpen,
    this.showOwner = true,
  });

  final PublicDeckSummary deck;
  final VoidCallback onOpen;
  final bool showOwner;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final users = deck.users;
    final large = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    return MergeSemantics(
      child: AppRowSurface(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.s12,
            AppSpace.s12,
            AppSpace.s16,
            AppSpace.s12,
          ),
          child: Row(
            spacing: AppSpace.s12,
            children: [
              NoteCover(
                cover: coverOf(
                  id: deck.id,
                  name: deck.name,
                  icon: deck.icon,
                  subject: deck.subject?.key,
                ),
                painted: 1,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpace.s4,
                  children: [
                    Text(
                      keepWords(deck.name),
                      semanticsLabel: deck.name,
                      style: AppType.bodyStrong,
                    ),
                    PublicDeckFacts(
                      deck: deck,
                      showOwner: showOwner,
                      showUsers: large,
                    ),
                  ],
                ),
              ),
              if (users != null && !large)
                Semantics(
                  label: l10n.publicDeckUsers(users),
                  excludeSemantics: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.publicDeckUserCount(users),
                        style: AppType.bodyStrong,
                      ),
                      Text(
                        l10n.publicDeckInUse,
                        style: AppType.caption.copyWith(color: colors.muted),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Who made [deck], how many cards it holds and how many people use it, side
/// by side, over more lines where they do not fit one.
class PublicDeckFacts extends StatelessWidget {
  const PublicDeckFacts({
    super.key,
    required this.deck,
    this.showOwner = true,
    this.showUsers = true,
  });

  final PublicDeckSummary deck;
  final bool showOwner;
  final bool showUsers;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = AppType.caption.copyWith(color: AppColors.of(context).muted);
    final owner = l10n.publicDeckOwner(deck.ownerName.value);
    return Wrap(
      spacing: AppSpace.s12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (showOwner)
          deck.official
              ? OfficialMark(l10n.appTitle)
              : Text(keepWords(owner), semanticsLabel: owner, style: style),
        Text(l10n.deckRowCards(deck.cardCount), style: style),
        if (deck.users case final users? when showUsers)
          Text(
            keepWords(l10n.publicDeckUsers(users)),
            semanticsLabel: l10n.publicDeckUsers(users),
            style: style,
          ),
      ],
    );
  }
}

/// [text], which names the service's own account, in the accent beside the
/// mascot.
class OfficialMark extends StatelessWidget {
  const OfficialMark(this.text, {super.key});

  static const _mascot = 20.0;

  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: AppSpace.s4,
    children: [
      const Mascot(expression: MascotExpression.thinking, size: _mascot),
      Flexible(
        child: Text(
          keepWords(text),
          semanticsLabel: text,
          style: AppType.caption.copyWith(color: AppColors.of(context).accent),
        ),
      ),
    ],
  );
}
