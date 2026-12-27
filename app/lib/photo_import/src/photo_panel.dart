import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/app_button.dart';
import '../../design/app_sheet.dart';
import '../../design/app_text_field.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import '../../refinement/refinement.dart';
import 'import_job.dart';
import 'source_words.dart';
import 'unread_place.dart';

/// Something of the photos the user is told of over the cards: a picture, what
/// it is, and what can be done, nothing where the user can do nothing about it.
class PhotoPanel extends StatelessWidget {
  const PhotoPanel({
    super.key,
    required this.picture,
    required this.message,
    this.note,
    this.actions = const [],
  });

  final Widget picture;
  final String message;

  /// A second line under [message].
  final String? note;
  final List<PanelAction> actions;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final note = this.note;
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(AppRadius.field),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.s8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpace.s12,
          children: [
            Row(
              spacing: AppSpace.s12,
              children: [
                picture,
                Expanded(
                  child: MergeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          keepWords(message),
                          semanticsLabel: message,
                          style: AppType.note.copyWith(
                            color: colors.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (note != null)
                          Text(
                            keepWords(note),
                            semanticsLabel: note,
                            style: AppType.note.copyWith(color: colors.muted),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (actions.isNotEmpty) _Actions(actions),
          ],
        ),
      ),
    );
  }
}

/// One action of a [PhotoPanel].
typedef PanelAction = ({String label, VoidCallback? onTap});

/// Up to two photos, the second over the first, as one [PhotoPanel]'s picture.
class PhotoPile extends StatelessWidget {
  const PhotoPile({super.key, required this.images});

  final List<ImageProvider?> images;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final shown = images.take(2).toList();
    return ExcludeSemantics(
      child: SizedBox(
        width: AppSize.pilePhoto.width + (shown.length - 1) * AppSpace.s32,
        height: AppSize.pilePhoto.height,
        child: Stack(
          children: [
            for (final (i, image) in shown.indexed)
              Positioned(
                left: i * AppSpace.s32,
                child: Container(
                  width: AppSize.pilePhoto.width,
                  height: AppSize.pilePhoto.height,
                  decoration: BoxDecoration(
                    color: colors.hairline,
                    borderRadius: BorderRadius.circular(AppRadius.chip),
                    boxShadow: [
                      if (i > 0)
                        BoxShadow(color: colors.surface, spreadRadius: 2),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: image == null
                      ? null
                      : Image(
                          image: ResizeImage.resizeIfNeeded(
                            thumbnailDecodeWidth,
                            null,
                            image,
                          ),
                          fit: BoxFit.cover,
                        ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The panel's actions side by side, or, where a large text size makes one
/// wider than its share, under each other.
class _Actions extends StatelessWidget {
  const _Actions(this.actions);

  final List<PanelAction> actions;

  @override
  Widget build(BuildContext context) {
    final buttons = [
      for (final (:label, :onTap) in actions)
        AppButton(
          label: label,
          variant: AppButtonVariant.flatTonal,
          onPressed: onTap,
        ),
    ];
    return isLargeText(context)
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.s8,
            children: buttons,
          )
        : Row(
            spacing: AppSpace.s8,
            children: [for (final button in buttons) Expanded(child: button)],
          );
  }
}

/// Whether the text is so large that what stands side by side goes under each
/// other.
bool isLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1) >= 1.5;

/// The part of [photo] around [place], or its top where the place is not
/// known, filling [width] by [height]; a tap opens the photo.
class PlacePhoto extends StatelessWidget {
  const PlacePhoto({
    super.key,
    required this.photo,
    required this.image,
    required this.place,
    required this.width,
    required this.height,
    required this.label,
    required this.onTap,
  });

  final JobPhoto photo;
  final ImageProvider image;
  final UnreadPlace place;
  final double width;
  final double height;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final size = photo.size ?? Size(width, height);
    final view = viewOf(place.box, size, width / height);
    final scale = width / view.width;
    final decode = size.width * scale * MediaQuery.devicePixelRatioOf(context);
    return Semantics(
      container: true,
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.chip),
          child: SizedBox(
            width: width,
            height: height,
            child: Stack(
              children: [
                Positioned(
                  left: -view.left * scale,
                  top: -view.top * scale,
                  width: size.width * scale,
                  height: size.height * scale,
                  child: Image(
                    image: ResizeImage.resizeIfNeeded(
                      math.min(size.width, decode).ceil(),
                      null,
                      image,
                    ),
                    fit: BoxFit.fill,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The part of a photo of [size] to show for [box], parts of its sides: of
  /// [aspect], width to height, with some of what is around the place, never
  /// past the photo's sides.
  static Rect viewOf(Rect? box, Size size, double aspect) {
    final place = box == null
        ? Rect.fromLTWH(0, 0, size.width, 0)
        : Rect.fromLTWH(
            box.left * size.width,
            box.top * size.height,
            box.width * size.width,
            box.height * size.height,
          );
    const around = 1.4;
    var width = math.max(place.width, place.height * aspect) * around;
    width = math.min(width, math.min(size.width, size.height * aspect));
    final height = width / aspect;
    return Rect.fromLTWH(
      (place.center.dx - width / 2).clamp(0, size.width - width),
      (place.center.dy - height / 2).clamp(
        0,
        math.max(0, size.height - height),
      ),
      width,
      height,
    );
  }
}

/// Asks what [place] of [photo] says, starting from [draft]; resolves to the
/// words once the user makes cards of them, and to null on a dismissal, with
/// [onDraft] told of every change. [words] calls it by its [index].
Future<String?> showWritePlaceSheet(
  BuildContext context, {
  required JobPhoto photo,
  required ImageProvider image,
  required UnreadPlace place,
  required SourceWords words,
  required int index,
  required String draft,
  required ValueChanged<String> onDraft,
  required VoidCallback onOpenPhoto,
}) => showAppSheet<String>(
  context,
  builder: (context) => _WordsSheet(
    title: AppLocalizations.of(context).unreadTitle,
    body: AppLocalizations.of(context).unreadBody,
    label: words.written,
    action: AppLocalizations.of(context).unreadMake,
    maxLength: maxMaterialChars,
    draft: draft,
    onDraft: onDraft,
    picture: LayoutBuilder(
      builder: (context, constraints) => PlacePhoto(
        photo: photo,
        image: image,
        place: place,
        width: constraints.maxWidth,
        height: AppSize.placePhotoHeight,
        label: words.view(index),
        onTap: onOpenPhoto,
      ),
    ),
  ),
);

/// Asks what to do to the cards in the user's words, as [showWritePlaceSheet]
/// asks for a place's.
Future<String?> showAskSheet(
  BuildContext context, {
  required String draft,
  required ValueChanged<String> onDraft,
}) => showAppSheet<String>(
  context,
  builder: (context) => _WordsSheet(
    title: AppLocalizations.of(context).refineInWords,
    body: AppLocalizations.of(context).refineAskBody,
    label: AppLocalizations.of(context).refineAskField,
    hint: AppLocalizations.of(context).refineAskHint,
    action: AppLocalizations.of(context).refineAskSend,
    maxLength: maxAskChars,
    draft: draft,
    onDraft: onDraft,
  ),
);

/// A sheet of one tall field, whose action waits for words in it.
class _WordsSheet extends StatefulWidget {
  const _WordsSheet({
    required this.title,
    required this.body,
    required this.label,
    this.hint,
    required this.action,
    required this.maxLength,
    required this.draft,
    required this.onDraft,
    this.picture,
  });

  final String title;
  final String body;

  /// The field's name to a screen reader.
  final String label;
  final String? hint;
  final String action;
  final int maxLength;
  final String draft;
  final ValueChanged<String> onDraft;
  final Widget? picture;

  @override
  State<_WordsSheet> createState() => _WordsSheetState();
}

class _WordsSheetState extends State<_WordsSheet> {
  late final _words = TextEditingController(text: widget.draft);

  @override
  void initState() {
    super.initState();
    _words.addListener(() {
      widget.onDraft(_words.text);
      setState(() {});
    });
  }

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final words = _words.text.trim();
    return AppSheet(
      title: widget.title,
      body: widget.body,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.s12,
        children: [
          ?widget.picture,
          Semantics(
            label: widget.label,
            child: AppTextField(
              controller: _words,
              hint: widget.hint,
              autofocus: true,
              minLines: 3,
              maxLines: 6,
              keyboardType: TextInputType.multiline,
              inputFormatters: [
                LengthLimitingTextInputFormatter(widget.maxLength),
              ],
            ),
          ),
        ],
      ),
      actions: [
        AppButton(
          label: widget.action,
          size: AppButtonSize.cta,
          onPressed: words.isEmpty
              ? null
              : () => Navigator.of(context).pop(words),
        ),
      ],
    );
  }
}
