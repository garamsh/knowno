import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../design/app_button.dart';
import '../../design/app_choice.dart';
import '../../design/app_chip.dart';
import '../../design/app_icon.dart';
import '../../design/app_menu.dart';
import '../../design/app_notice.dart';
import '../../design/app_sheet.dart';
import '../../design/app_text_field.dart';
import '../../design/mascot.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import '../../photo_import/photo_import.dart';
import 'assistant_client.dart';
import 'assistant_controller.dart';
import 'conversation.dart';
import 'proposal_view.dart';
import 'protocol.dart';
import 'reply_markdown.dart';
import 'providers.dart';

/// Opens the note [deckId], over the chat, from [context]. `home/` supplies
/// it: a note is another domain's screen.
typedef OpenNote = Future<void> Function(BuildContext context, String deckId);

/// 말랑이's chat: one conversation kept on the device, its turns, 말랑이's
/// reply streaming in, a question's quick replies, its proposals with their
/// checks, and at the foot the open proposal's "n장 추가" over the message
/// field. A note it added opens through [openNote] over the chat, so back
/// returns to the same turns, scroll and draft.
///
/// While the app does not offer the chat ([assistantOfferedProvider]), it is
/// "지난 대화": the turns as they were, each proposal not added with its
/// "n장 추가" under it, and "대화 지우기", which closes the screen; nothing in
/// it sends a message.
class AssistantChatScreen extends ConsumerStatefulWidget {
  const AssistantChatScreen({super.key, required this.openNote});

  final OpenNote openNote;

  @override
  ConsumerState<AssistantChatScreen> createState() =>
      _AssistantChatScreenState();
}

class _AssistantChatScreenState extends ConsumerState<AssistantChatScreen> {
  late final AssistantController _chat;
  late final TextEditingController _text;

  late final _past = !ref.read(assistantOfferedProvider);

  /// The proposal last asked to be added, whose failure is told by it.
  String? _adding;

  @override
  void initState() {
    super.initState();
    _chat = ref.read(assistantProvider.notifier);
    _text = TextEditingController(
      text: ref.read(assistantProvider).conversation.draft,
    );
    if (!_past) unawaited(_chat.refreshAllowance());
  }

  @override
  void dispose() {
    _chat.leave();
    _text.dispose();
    super.dispose();
  }

  /// The photos waiting to go with the next message, as JPEG bytes.
  final _staged = <Uint8List>[];

  /// A message of its own: a quick reply or a remade group.
  void _send(String text) => unawaited(_chat.send(text));

  /// The message field's text with the staged photos. A message that was not
  /// sent keeps both.
  Future<void> _submit() async {
    final sent = await _chat.send(_text.text, photos: [..._staged]);
    if (!sent || !mounted) return;
    _text.clear();
    setState(_staged.clear);
  }

  /// Lets the user take or pick photos to stage, up to the most a job reads.
  Future<void> _attach() async {
    final source = ref.read(assistantPhotoSourceProvider);
    if (source == null) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final choice = await showAppChoice<PhotoOrigin>(
      context,
      title: l10n.assistantPhotoAttach,
      options: [
        (title: l10n.photoCamera, value: PhotoOrigin.camera),
        (title: l10n.photoAlbum, value: PhotoOrigin.album),
      ],
    );
    if (choice == null || !mounted) return;
    final room = maxPhotos - _staged.length;
    final added = <Uint8List>[];
    try {
      switch (choice.value) {
        case PhotoOrigin.camera:
          if (await source.takePhoto() case final photo?) {
            added.add(photo.bytes);
          }
        case PhotoOrigin.album:
          final picks = await source.pickFromLibrary(limit: room);
          for (final pick in picks ?? <PickedPhoto>[]) {
            try {
              added.add((await pick()).bytes);
            } on PhotoUnreadable {
              // The others are kept.
            }
          }
      }
    } on PhotoImportFailure {
      messenger.showSnackBar(AppNotice(l10n.assistantPhotoPickFailed));
    }
    if (!mounted) return;
    setState(() => _staged.addAll(added.take(room)));
  }

  Future<void> _clear() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirm(
      context,
      title: l10n.assistantClearTitle,
      consequence: l10n.assistantClearBody,
      confirmLabel: l10n.assistantClearConfirm,
    );
    if (!confirmed || !mounted) return;
    if (_past) Navigator.of(context).pop();
    _chat.clear();
    _text.clear();
  }

  /// The way to add [shown], a proposal of [turn]'s, under it: in "지난 대화",
  /// where no field at the foot leads to one proposal; null once it is added
  /// or a later turn shows it again.
  Widget? _addPast(ChatState chat, AssistantTurn turn, ShownProposal shown) {
    final id = shown.proposal.id;
    if (!_past ||
        shown.added != null ||
        !chat.conversation.showsLast(turn, id)) {
      return null;
    }
    final asked = _adding == id;
    return _AddProposal(
      shown: shown,
      loading: asked && chat.committing,
      failure: asked ? chat.commitFailure : null,
      onAdd: chat.committing
          ? null
          : () {
              setState(() => _adding = id);
              unawaited(_chat.commit(turn.id, shown));
            },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final chat = ref.watch(assistantProvider);
    final turns = chat.conversation.turns;
    final last = chat.conversation.lastTurn;
    final lastReply = turns.whereType<AssistantTurn>().lastOrNull;
    // The open proposal: the last one shown, not yet added, once its reply
    // has ended.
    final open = _past || lastReply?.ending == null
        ? null
        : lastReply!.proposals.where((one) => one.added == null).lastOrNull;
    final status = chat.status;
    // A run of 말랑이's turns shows its profile and name once, on its first
    // item; a turn that draws nothing takes no part in a run.
    final starts = <String>{};
    var inRun = false;
    for (final turn in turns) {
      switch (turn) {
        case UserTurn(auto: true):
          break;
        case UserTurn() || ContextTurn():
          inRun = false;
        case AssistantTurn() when _drawsAnything(turn, past: _past):
          if (!inRun) starts.add(turn.id);
          inRun = true;
        case AssistantTurn():
          break;
      }
    }
    // From the send until the reply's first text.
    final typing =
        (status is ChatStreaming || status is ChatWaiting) &&
        (last is UserTurn ||
            (last is AssistantTurn &&
                last.ending == null &&
                last.text.isEmpty));
    final refused = status is ChatRefused;
    // Only the last run's profile takes the face of the state.
    final lastProfile = last == null
        ? _emptyProfile
        : refused && !inRun
        ? _refusalProfile
        : typing && !inRun
        ? _typingProfile
        : starts.isEmpty
        ? null
        : [for (final turn in turns) turn.id].lastWhere(starts.contains);
    final face = _faceOf(chat, last);
    MascotExpression faceOf(String profile) =>
        profile == lastProfile ? face : MascotExpression.thinking;
    final items = <Widget>[
      if (last == null && !_past)
        _EmptyChat(face: faceOf(_emptyProfile), text: l10n.assistantEmpty),
      for (final turn in turns)
        switch (turn) {
          ContextTurn() => _Notice(
            text: l10n.assistantFromNote(turn.text),
            centred: true,
          ),
          // The message that goes when a photo job is done is not drawn: the
          // job's own line says so.
          UserTurn(auto: true) => const SizedBox.shrink(),
          UserTurn() => _UserBubble(turn: turn),
          AssistantTurn() when !_drawsAnything(turn, past: _past) =>
            const SizedBox.shrink(),
          AssistantTurn() => _ReplyView(
            key: ValueKey(turn.id),
            turn: turn,
            isLast: identical(turn, last),
            busy: chat.busy,
            face: starts.contains(turn.id) ? faceOf(turn.id) : null,
            past: _past,
            addOf: (one) => _addPast(chat, turn, one),
            onSend: _send,
            onCheck: (proposalId, groupId, ids) =>
                _chat.check(turn.id, proposalId, groupId, ids),
            onOpenNote: (deckId) => widget.openNote(context, deckId),
            onRetry: _chat.retry,
            onCancelJob: _chat.cancelJob,
          ),
        },
      if (typing)
        _Typing(
          face: inRun ? null : faceOf(_typingProfile),
          line: switch (last) {
            AssistantTurn(interim: final interim?) => plainLine(interim),
            _ => '',
          },
        ),
      if (chat.status is ChatUploading)
        _Notice(text: l10n.assistantUploading, status: true),
      if (chat.status is ChatWaiting)
        _Notice(text: l10n.assistantWaiting, status: true),
      if (chat.status case ChatRefused(:final refusal))
        _Beside(
          face: inRun ? null : faceOf(_refusalProfile),
          child: _RefusalView(refusal: refusal, onRetry: _chat.retryRefused),
        ),
    ];
    final spent = status is ChatRefused && status.refusal is RateLimited;
    return Scaffold(
      backgroundColor: colors.ground,
      body: SafeArea(
        child: Column(
          children: [
            _Header(
              title: _past ? l10n.assistantPast : l10n.assistantName,
              share: chat.allowance?.leftShare,
              onClear: turns.isNotEmpty && !chat.busy ? _clear : null,
            ),
            Expanded(
              child: ListView.builder(
                reverse: true,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.gutter,
                  vertical: AppSpace.s16,
                ),
                itemCount: items.length,
                itemBuilder: (context, index) => Padding(
                  padding: const EdgeInsets.only(top: AppSpace.s16),
                  child: items[items.length - 1 - index],
                ),
              ),
            ),
            if (!_past)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.gutter,
                  AppSpace.s8,
                  AppSpace.gutter,
                  AppSpace.s16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpace.s8,
                  children: [
                    if (open != null && !chat.busy)
                      _AddProposal(
                        shown: open,
                        loading: chat.committing,
                        failure: chat.commitFailure,
                        onAdd: () =>
                            unawaited(_chat.commit(lastReply!.id, open)),
                      ),
                    if (!spent)
                      _MessageField(
                        controller: _text,
                        status: chat.status,
                        staged: _staged,
                        onAttach:
                            ref.watch(assistantPhotoSourceProvider) == null
                            ? null
                            : _attach,
                        onRemove: (at) => setState(() => _staged.removeAt(at)),
                        onChanged: _chat.setDraft,
                        onSend: _submit,
                        onStop: _chat.stop,
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The mascot's face for what the chat shows: sleepy once the day is used,
/// sad on a failure, happy once cards were added.
MascotExpression _faceOf(ChatState chat, Turn? last) {
  if (chat.status case ChatRefused(:final refusal)) {
    return refusal is RateLimited
        ? MascotExpression.sleepy
        : MascotExpression.sad;
  }
  if (last is AssistantTurn) {
    if (last.ending == Ending.modelError) return MascotExpression.sad;
    if (last.proposals.any((one) => one.added != null)) {
      return MascotExpression.happy;
    }
  }
  return MascotExpression.thinking;
}

/// "n장 추가", or "n장 바꾸기", for the cards checked in [shown], under why the
/// last try failed.
class _AddProposal extends StatelessWidget {
  const _AddProposal({
    required this.shown,
    required this.loading,
    required this.failure,
    required this.onAdd,
  });

  final ShownProposal shown;
  final bool loading;
  final CommitFailure? failure;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.s8,
      children: [
        if (failure case final failure?)
          Text(
            switch (failure) {
              CommitFailure.refused => l10n.assistantCommitRefused,
              CommitFailure.signIn => l10n.assistantCommitSignIn,
              CommitFailure.failed => l10n.assistantCommitFailed,
            },
            style: AppType.secondary.copyWith(
              color: AppColors.of(context).dontKnowText,
            ),
          ),
        AppButton(
          label: shown.proposal.kind == ProposalKind.changes
              ? l10n.assistantChange(shown.checkedCount)
              : l10n.assistantAdd(shown.checkedCount),
          size: AppButtonSize.cta,
          loading: loading,
          onPressed: shown.checkedCount == 0 ? null : onAdd,
        ),
      ],
    );
  }
}

/// The bar of the way back, [title] with the day's [share] left under it,
/// centred, and ⋯ with "대화 지우기" while [onClear] is given.
class _Header extends StatelessWidget {
  const _Header({required this.title, required this.share, this.onClear});

  final String title;
  final int? share;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.s8,
        vertical: AppSpace.s8,
      ),
      child: Row(
        spacing: AppSpace.s8,
        children: [
          const BackButton(),
          Expanded(
            child: Column(
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: AppType.bodyStrong.copyWith(color: colors.ink),
                  ),
                ),
                if (share != null)
                  Text(
                    l10n.assistantShareLeft(share!),
                    style: AppType.secondary.copyWith(color: colors.muted),
                  ),
              ],
            ),
          ),
          AppMenu(
            items: [
              MenuItemButton(
                onPressed: onClear,
                child: AppMenuLabel(l10n.assistantClear),
              ),
            ],
            builder: (context, controller, _) => IconButton(
              tooltip: l10n.assistantMenu,
              icon: const AppIcon(AppGlyph.more),
              onPressed: () =>
                  controller.isOpen ? controller.close() : controller.open(),
              style: IconButton.styleFrom(
                minimumSize: const Size.square(kMinInteractiveDimension),
                foregroundColor: colors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const _emptyProfile = 'empty';
const _typingProfile = 'typing';
const _refusalProfile = 'refusal';

/// Whether [turn] draws any of its content: its text, job, sources,
/// proposals, question or an ending to tell. The [past] chat tells no ending
/// and follows no job.
bool _drawsAnything(AssistantTurn turn, {required bool past}) =>
    turn.text.isNotEmpty ||
    _jobDrawn(turn, past: past) != null ||
    turn.citations.isNotEmpty ||
    turn.proposals.isNotEmpty ||
    turn.choice != null ||
    (!past && turn.ending != null && turn.ending != Ending.ok);

/// The photo job [turn] draws: none still reading in the [past] chat, which
/// asks after none.
JobProgress? _jobDrawn(AssistantTurn turn, {required bool past}) =>
    past && turn.job?.state == JobState.running ? null : turn.job;

/// 말랑이's profile: its mascot in [face] on a rounded square of light coral.
class _Profile extends StatelessWidget {
  const _Profile({required this.face, this.large = false});

  final MascotExpression face;
  final bool large;

  /// How wide the profile is beside a bubble, and in the empty chat.
  static const small = 40.0;
  static const _large = 96.0;

  @override
  Widget build(BuildContext context) {
    final side = large ? _large : small;
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.of(context).deckPeach,
          borderRadius: BorderRadius.circular(
            large ? AppRadius.card : AppRadius.field,
          ),
        ),
        child: SizedBox.square(
          dimension: side,
          child: Center(
            child: Mascot(expression: face, size: side * 0.8),
          ),
        ),
      ),
    );
  }
}

/// The empty chat: the large profile, "말랑이" and what to memorise.
class _EmptyChat extends StatelessWidget {
  const _EmptyChat({required this.face, required this.text});

  final MascotExpression face;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s40),
      child: Column(
        spacing: AppSpace.s8,
        children: [
          _Profile(face: face, large: true),
          ExcludeSemantics(
            child: Text(
              AppLocalizations.of(context).assistantName,
              style: AppType.bodyStrong.copyWith(color: colors.ink),
            ),
          ),
          Text(
            text,
            textAlign: TextAlign.center,
            style: AppType.body.copyWith(color: colors.muted),
          ),
        ],
      ),
    );
  }
}

/// [child] beside 말랑이's profile with its name above, where [face] is
/// given, and in the profile's place, bare, where it is null: a later item of
/// the same run.
class _Beside extends StatelessWidget {
  const _Beside({required this.face, required this.child});

  final MascotExpression? face;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final face = this.face;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpace.s8,
      children: [
        SizedBox(
          width: _Profile.small,
          child: face == null ? null : _Profile(face: face),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.s4,
            children: [
              if (face != null)
                ExcludeSemantics(
                  child: Text(
                    AppLocalizations.of(context).assistantName,
                    style: AppType.secondary.copyWith(color: colors.muted),
                  ),
                ),
              child,
            ],
          ),
        ),
      ],
    );
  }
}

/// The sign that a reply is being made: a bubble of three dots rising in
/// turn, with the passing [line] beside it where the server sent one.
class _Typing extends StatelessWidget {
  const _Typing({required this.face, required this.line});

  final MascotExpression? face;
  final String line;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    return _Beside(
      face: face,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpace.s12,
          children: [
            Semantics(
              liveRegion: true,
              label: l10n.assistantThinking,
              excludeSemantics: true,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border.all(color: colors.hairline),
                  borderRadius: BorderRadius.circular(AppRadius.row),
                ),
                child: const Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: AppSpace.s16,
                    vertical: AppSpace.s16,
                  ),
                  child: _TypingDots(),
                ),
              ),
            ),
            if (line.isNotEmpty)
              Flexible(child: _Notice(text: line, status: true, oneLine: true)),
          ],
        ),
      ),
    );
  }
}

/// Three dots that rise in turn, standing still under reduce motion.
class _TypingDots extends StatefulWidget {
  const _TypingDots();

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  static const _dot = 8.0;
  static const _rise = 4.0;
  static const _delay = 0.15;

  late final _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _loop.stop();
      _loop.value = 0;
    } else if (!_loop.isAnimating) {
      unawaited(_loop.repeat());
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return AnimatedBuilder(
      animation: _loop,
      builder: (context, _) => SizedBox(
        height: _dot + _rise,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: AppSpace.s4,
          children: [
            for (var at = 0; at < 3; at++)
              Transform.translate(
                offset: Offset(
                  0,
                  -_rise *
                      math.max(
                        0.0,
                        math.sin(
                          2 * math.pi * ((_loop.value - at * _delay) % 1),
                        ),
                      ),
                ),
                child: DecoratedBox(
                  key: ValueKey('typing-dot-$at'),
                  decoration: BoxDecoration(
                    color: colors.muted,
                    shape: BoxShape.circle,
                  ),
                  child: const SizedBox.square(dimension: _dot),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The user's message, at the end of the line.
class _UserBubble extends StatelessWidget {
  const _UserBubble({required this.turn});

  final UserTurn turn;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: FractionallySizedBox(
        widthFactor: 0.85,
        alignment: AlignmentDirectional.centerEnd,
        child: Semantics(
          label:
              '${l10n.assistantMe}: ${[if (turn.photos.isNotEmpty) l10n.assistantPhotos(turn.photos.length), turn.text].where((part) => part.isNotEmpty).join(', ')}',
          excludeSemantics: true,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.brandTint,
              borderRadius: BorderRadius.circular(AppRadius.row),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.s16,
                vertical: AppSpace.s12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (turn.photos.isNotEmpty)
                    Text(
                      l10n.assistantPhotos(turn.photos.length),
                      style: AppType.bodyStrong.copyWith(color: colors.ink),
                    ),
                  if (turn.text.isNotEmpty)
                    Text(
                      keepWords(turn.text),
                      style: AppType.body.copyWith(color: colors.ink),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 말랑이's text in a bubble at the start of the line, as the user's is at
/// its end, named [label] with its content's own semantics kept, so a link in
/// it can be activated.
class _ReplyBubble extends StatelessWidget {
  const _ReplyBubble({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: FractionallySizedBox(
        widthFactor: 0.92,
        alignment: AlignmentDirectional.centerStart,
        child: Semantics(
          label: label,
          container: true,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border.all(color: colors.hairline),
              borderRadius: BorderRadius.circular(AppRadius.row),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.s16,
                vertical: AppSpace.s12,
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// 말랑이's turn: its text, sources, proposals, question and how it ended. In
/// the [past] chat it offers nothing that would send a message.
class _ReplyView extends StatelessWidget {
  const _ReplyView({
    super.key,
    required this.turn,
    required this.isLast,
    required this.busy,
    required this.face,
    required this.past,
    required this.addOf,
    required this.onSend,
    required this.onCheck,
    required this.onOpenNote,
    required this.onRetry,
    required this.onCancelJob,
  });

  final AssistantTurn turn;
  final bool isLast;
  final bool busy;

  /// The face of the profile this turn begins a run with; null for a later
  /// turn of the run.
  final MascotExpression? face;
  final bool past;

  /// What adds a proposal, drawn under it; null for none.
  final Widget? Function(ShownProposal shown) addOf;
  final ValueChanged<String> onSend;
  final void Function(String proposalId, String groupId, List<String> ids)
  onCheck;
  final ValueChanged<String> onOpenNote;
  final VoidCallback onRetry;
  final VoidCallback onCancelJob;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final ending = turn.ending;
    final choice = turn.choice;
    return _Beside(
      face: face,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.s12,
        children: [
          if (turn.text.isNotEmpty)
            _ReplyBubble(
              label: l10n.assistantName,
              child: ReplyMarkdown(
                turn.text,
                onLink: (uri) => _openLink(context, uri),
              ),
            ),
          if (_jobDrawn(turn, past: past) case final job?)
            _JobView(job: job, onCancel: onCancelJob),
          if (turn.citations.isNotEmpty)
            Semantics(
              container: true,
              label: l10n.assistantSources,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final citation in turn.citations)
                    _CitationLink(citation: citation),
                ],
              ),
            ),
          for (final (one, add) in [
            for (final one in turn.proposals) (one, addOf(one)),
          ]) ...[
            ProposalView(
              key: ValueKey(one.proposal.id),
              shown: one,
              disabled: busy || ending == null,
              onCheck: past && add == null
                  ? null
                  : (groupId, ids) => onCheck(one.proposal.id, groupId, ids),
              onRemake: past
                  ? null
                  : (group, form) => onSend(
                      l10n.assistantRemake(group.title, formName(l10n, form)),
                    ),
              onOpenNote: onOpenNote,
            ),
            ?add,
          ],
          if (choice != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpace.s8,
              children: [
                Text(
                  keepWords(choice.prompt),
                  semanticsLabel: choice.prompt,
                  style: AppType.bodyStrong.copyWith(color: colors.ink),
                ),
                if (isLast && !busy && !past)
                  Wrap(
                    spacing: AppSpace.s8,
                    runSpacing: AppSpace.s8,
                    children: [
                      for (final option in choice.options)
                        AppChip.action(
                          label: option,
                          onPressed: () => onSend(option),
                        ),
                    ],
                  ),
              ],
            ),
          if (!past && ending != null && ending != Ending.ok)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Notice(
                  text: switch (ending) {
                    Ending.modelError => l10n.assistantModelError,
                    Ending.cut => l10n.assistantCut,
                    Ending.limit => l10n.assistantLimit,
                    _ => l10n.assistantStopped,
                  },
                ),
                if ((ending == Ending.modelError || ending == Ending.limit) &&
                    isLast &&
                    !busy)
                  AppButton(
                    label: l10n.retry,
                    variant: AppButtonVariant.text,
                    size: AppButtonSize.header,
                    onPressed: onRetry,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// A source a reply cites, opened outside the app when it is a web address.
class _CitationLink extends StatelessWidget {
  const _CitationLink({required this.citation});

  final Citation citation;

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(citation.url);
    final web = uri != null && (uri.scheme == 'http' || uri.scheme == 'https');
    final label = citation.title.isEmpty ? citation.url : citation.title;
    if (!web) {
      return Text(
        label,
        style: AppType.secondary.copyWith(color: AppColors.of(context).muted),
      );
    }
    return AppButton(
      label: label,
      variant: AppButtonVariant.link,
      onPressed: () => _openLink(context, uri),
    );
  }
}

/// Opens [uri] in the system browser, and says so where it did not open.
Future<void> _openLink(BuildContext context, Uri uri) async {
  final messenger = ScaffoldMessenger.of(context);
  final notOpened = AppLocalizations.of(context).linkNotOpened;
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
  } on PlatformException {
    // Said below, as a link that did not open.
  }
  messenger.showSnackBar(AppNotice(notOpened));
}

/// A line of what is true under a reply, read as a status while [status].
class _Notice extends StatelessWidget {
  const _Notice({
    required this.text,
    this.status = false,
    this.centred = false,
    this.oneLine = false,
  });

  final String text;
  final bool status;
  final bool centred;

  /// Cut to one line, for text that is not ours and may be long.
  final bool oneLine;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: status,
    child: Text(
      keepWords(text),
      semanticsLabel: text,
      textAlign: centred ? TextAlign.center : null,
      maxLines: oneLine ? 1 : null,
      overflow: oneLine ? TextOverflow.ellipsis : null,
      style: AppType.secondary.copyWith(color: AppColors.of(context).muted),
    ),
  );
}

/// A photo job's line under 말랑이's reply: how far it has read over a bar and
/// "읽기 취소" while it runs; that it is done, or that it was cancelled.
class _JobView extends StatelessWidget {
  const _JobView({required this.job, required this.onCancel});

  final JobProgress job;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final text = switch (job.state) {
      JobState.running => l10n.assistantJobProgress(job.finished, job.photos),
      JobState.done => l10n.assistantJobDone(job.photos),
      JobState.cancelled => l10n.assistantJobCancelled,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.s8,
      children: [
        Semantics(
          liveRegion: job.state == JobState.running,
          child: Text(
            keepWords(text),
            semanticsLabel: text,
            style: AppType.bodyStrong.copyWith(color: colors.ink),
          ),
        ),
        if (job.state == JobState.running) ...[
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.field),
              child: LinearProgressIndicator(
                value: job.photos == 0 ? null : job.finished / job.photos,
                minHeight: AppSize.progress,
                color: colors.accent,
                backgroundColor: colors.edge,
              ),
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              label: l10n.assistantJobCancel,
              variant: AppButtonVariant.text,
              size: AppButtonSize.header,
              onPressed: onCancel,
            ),
          ),
        ],
      ],
    );
  }
}

/// Why the last message was not answered, with "다시 시도" where sending it
/// again can help.
class _RefusalView extends StatelessWidget {
  const _RefusalView({required this.refusal, required this.onRetry});

  final MessageRefusal refusal;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (text, retry) = switch (refusal) {
      RateLimited() => (l10n.assistantRateLimited, false),
      Busy() => (l10n.assistantBusy, true),
      SignInNeeded() => (l10n.assistantSignIn, false),
      Suspended() => (l10n.assistantSuspended, false),
      TooLong() => (l10n.assistantTooLong, false),
      Unavailable() => (l10n.assistantUnavailable, true),
      Unreachable() => (l10n.assistantUnreachable, true),
      PhotoUploadFailed() => (l10n.assistantUploadFailed, false),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            keepWords(text),
            semanticsLabel: text,
            style: AppType.body.copyWith(color: AppColors.of(context).ink),
          ),
        ),
        if (retry)
          AppButton(
            label: l10n.retry,
            variant: AppButtonVariant.text,
            size: AppButtonSize.header,
            onPressed: onRetry,
          ),
      ],
    );
  }
}

/// The message field with its photo button and the staged photos above it,
/// and its send button, which is "멈추기" while a reply streams in.
class _MessageField extends StatelessWidget {
  const _MessageField({
    required this.controller,
    required this.status,
    required this.staged,
    required this.onAttach,
    required this.onRemove,
    required this.onChanged,
    required this.onSend,
    required this.onStop,
  });

  final TextEditingController controller;
  final ChatStatus status;
  final List<Uint8List> staged;

  /// Null while the app has no way to take a photo.
  final VoidCallback? onAttach;
  final ValueChanged<int> onRemove;
  final ValueChanged<String> onChanged;
  final VoidCallback onSend;
  final VoidCallback onStop;

  /// How wide and high a staged photo is.
  static const _thumb = 56.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final streaming = status is ChatStreaming;
    final busy = streaming || status is ChatWaiting || status is ChatUploading;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.s8,
      children: [
        if (staged.isNotEmpty)
          SizedBox(
            height: _thumb,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: staged.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpace.s8),
              itemBuilder: (context, at) => Semantics(
                button: true,
                label: l10n.assistantPhotoRemove,
                excludeSemantics: true,
                onTap: () => onRemove(at),
                child: GestureDetector(
                  onTap: () => onRemove(at),
                  child: Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.field),
                        child: Image.memory(
                          staged[at],
                          width: _thumb,
                          height: _thumb,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: AppSpace.s4,
                        right: AppSpace.s4,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.ink,
                            shape: BoxShape.circle,
                          ),
                          child: AppIcon(
                            AppGlyph.close,
                            size: AppSize.checkIcon,
                            color: colors.onInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: AppSpace.s8,
          children: [
            if (onAttach != null)
              IconButton(
                tooltip: l10n.assistantPhotoAttach,
                // The picture has colours of its own, which a button
                // that cannot be pressed does not take.
                icon: AppIcon(
                  AppGlyph.photo,
                  color: busy ? Theme.of(context).disabledColor : null,
                ),
                onPressed: busy ? null : onAttach,
                style: IconButton.styleFrom(
                  minimumSize: const Size.square(AppSize.field),
                  foregroundColor: colors.ink,
                ),
              ),
            Expanded(
              child: AppTextField(
                controller: controller,
                hint: l10n.assistantMessageHint,
                minLines: 1,
                maxLines: 5,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(maxMessageLength),
                ],
                onChanged: onChanged,
              ),
            ),
            ListenableBuilder(
              listenable: controller,
              builder: (context, _) => IconButton.filled(
                tooltip: streaming ? l10n.assistantStop : l10n.assistantSend,
                icon: AppIcon(
                  streaming ? AppGlyph.stop : AppGlyph.send,
                  size: AppSize.smallIcon,
                ),
                onPressed: streaming
                    ? onStop
                    : busy || (controller.text.trim().isEmpty && staged.isEmpty)
                    ? null
                    : onSend,
                style: IconButton.styleFrom(
                  minimumSize: const Size.square(AppSize.field),
                  backgroundColor: colors.ink,
                  foregroundColor: colors.onInk,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
