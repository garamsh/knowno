import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../design/app_button.dart';
import '../../design/bottom_actions.dart';
import '../../design/faded_end.dart';
import '../../design/round_check.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'allowance_words.dart';
import 'extraction_client.dart';
import 'open_pdf.dart';
import 'page_pictures.dart';

/// The pages of a PDF, to choose those cards are made of. Once as many are
/// chosen as the plan takes, the others are dimmed; on a plan of one page at a
/// time, choosing another takes the place of the one chosen.
class PagesView extends StatelessWidget {
  const PagesView({
    super.key,
    required this.pdf,
    required this.chosen,
    required this.allowance,
    required this.most,
    required this.preparing,
    required this.starting,
    required this.onClose,
    required this.onChoose,
    required this.onMake,
    required this.onLearnPlus,
  });

  final OpenPdf pdf;

  /// The numbers of the pages chosen.
  final Set<int> chosen;

  /// What the plan lets through; null while it is not known.
  final ExtractionAllowance? allowance;

  /// How many pages cards may be made of now, at least one.
  final int most;

  /// How many of the pages chosen are turned into pictures already; null while
  /// none is being.
  final int? preparing;

  /// Whether making the cards has been asked for and is about to begin.
  final bool starting;

  final VoidCallback onClose;

  /// Chooses the page numbered so, or no longer.
  final ValueChanged<int> onChoose;
  final VoidCallback onMake;

  /// Opens the offer of a plan that takes several pages; null where none is
  /// made.
  final VoidCallback? onLearnPlus;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final allowance = this.allowance;
    final single = allowance?.single ?? false;
    final full = !single && chosen.length >= most;
    final note = AppType.note.copyWith(color: colors.muted);
    final preparing = this.preparing;
    final onLearnPlus = this.onLearnPlus;
    final large = MediaQuery.textScalerOf(context).scale(1) >= 2;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: l10n.close,
          icon: const Icon(LucideIcons.x),
          onPressed: onClose,
        ),
      ),
      body: SafeArea(
        top: false,
        child: FadedEnd(
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.gutter,
                  AppSpace.s4,
                  AppSpace.gutter,
                  AppSpace.s20,
                ),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpace.s4,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          keepWords(l10n.pagesTitle),
                          semanticsLabel: l10n.pagesTitle,
                          style: AppType.title.copyWith(color: colors.ink),
                        ),
                      ),
                      Text(
                        l10n.pagesOf(pdf.name, pdf.pages.count),
                        style: note,
                      ),
                      if (allowance != null)
                        Text(
                          keepWords(describePickPages(l10n, allowance)),
                          semanticsLabel: describePickPages(l10n, allowance),
                          style: note,
                        ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.gutter,
                  0,
                  AppSpace.gutter,
                  AppSpace.s28,
                ),
                sliver: SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: large ? 2 : 3,
                    mainAxisSpacing: AppSpace.s12,
                    crossAxisSpacing: AppSpace.s12,
                    childAspectRatio: AppSize.pageCell.aspectRatio,
                  ),
                  itemCount: pdf.pages.count,
                  itemBuilder: (context, i) {
                    final page = i + 1;
                    final on = chosen.contains(page);
                    final free = !starting && preparing == null;
                    return _Page(
                      key: ValueKey(page),
                      number: page,
                      pictures: pdf.pictures,
                      on: on,
                      held: full && !on,
                      onTap: free && (on || !full)
                          ? () => onChoose(page)
                          : null,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (preparing != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.s8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  l10n.pagesPreparing(preparing, chosen.length),
                  style: note,
                ),
              ),
            )
          else if (single && onLearnPlus != null)
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpace.s8,
              children: [
                Text(l10n.pagesPlus, style: note),
                AppButton(
                  label: l10n.planLearnPlus,
                  variant: AppButtonVariant.accentText,
                  onPressed: onLearnPlus,
                ),
              ],
            ),
          BottomActions(
            secondary: AppButton(
              label: single || chosen.isEmpty
                  ? l10n.makeCards
                  : l10n.makeCardsOfPages(chosen.length),
              size: AppButtonSize.cta,
              loading: starting || preparing != null,
              onPressed: chosen.isEmpty ? null : onMake,
            ),
          ),
        ],
      ),
    );
  }
}

/// One page of the grid: its picture from the top, over its number and
/// whether it is chosen.
class _Page extends StatefulWidget {
  const _Page({
    super.key,
    required this.number,
    required this.pictures,
    required this.on,
    required this.held,
    required this.onTap,
  });

  final int number;
  final PagePictures pictures;
  final bool on;

  /// Whether it is dimmed, as many being chosen as may be.
  final bool held;
  final VoidCallback? onTap;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  @override
  void initState() {
    super.initState();
    widget.pictures.ask(widget.number);
  }

  @override
  void dispose() {
    widget.pictures.leave(widget.number);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final radius = BorderRadius.circular(AppRadius.chip);
    return Semantics(
      container: true,
      button: true,
      enabled: widget.onTap != null,
      checked: widget.on,
      label: AppLocalizations.of(context).pageNumber(widget.number),
      excludeSemantics: true,
      onTap: widget.onTap,
      child: GestureDetector(
        onTap: widget.onTap,
        child: Opacity(
          opacity: widget.held ? AppFade.held : 1,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: radius,
              border: widget.on
                  ? Border.all(
                      color: colors.accent,
                      width: AppSize.pageRing,
                      strokeAlign: BorderSide.strokeAlignOutside,
                    )
                  : null,
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: ColoredBox(
                color: colors.surface,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ListenableBuilder(
                        listenable: widget.pictures,
                        builder: (context, _) =>
                            switch (widget.pictures.of(widget.number)) {
                              final picture? => Image(
                                image: picture,
                                fit: BoxFit.fitWidth,
                                alignment: Alignment.topCenter,
                                gaplessPlayback: true,
                              ),
                              null => const SizedBox.expand(),
                            },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(AppSpace.s8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${widget.number}',
                            style: AppType.note.copyWith(color: colors.muted),
                          ),
                          RoundCheck(on: widget.on),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
