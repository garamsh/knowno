import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/app_button.dart';
import '../../design/app_icon.dart';
import '../../design/app_notice.dart';
import '../../design/settings_list.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'ai_connections.dart';
import 'ai_pictures.dart';
import 'legal.dart';

/// Reads the connections again when the user is back from Claude, and leaves
/// with true once Claude's is among them.
mixin _Checking<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  late final AppLifecycleListener _lifecycle;

  /// The clients connected before Claude was opened, or null until it is.
  Set<String>? _before;

  /// Whether a check the user asked for found nothing.
  var missed = false;
  var _checking = false;

  bool get opened => _before != null;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (opened) check(asked: false);
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> openClaude(Uri uri) async {
    final known = ref.read(aiConnectionsProvider).value ?? const [];
    setState(() {
      _before ??= {for (final one in known) one.clientId};
      missed = false;
    });
    await openLegalLink(context, ref, uri);
  }

  Future<void> check({required bool asked}) async {
    if (_checking) return;
    _checking = true;
    final messenger = ScaffoldMessenger.of(context);
    final failed = AppLocalizations.of(context).aiListFailed;
    try {
      final now = await ref.refresh(aiConnectionsProvider.future);
      if (!mounted) return;
      final before = _before ?? const <String>{};
      final added = now.where((one) => !before.contains(one.clientId));
      final made = added
          .where((one) => one.isClaude)
          .followedBy(now.where((one) => one.isClaude))
          .followedBy(added)
          .firstOrNull;
      // A page over this one is checking for itself.
      if (ModalRoute.of(context)?.isCurrent != true) return;
      if (made != null) {
        Navigator.of(context).pop(made.clientId);
      } else if (asked) {
        setState(() => missed = true);
      }
    } on Exception {
      if (mounted) {
        setState(() => missed = false);
        messenger.showSnackBar(AppNotice(failed));
      }
    } finally {
      _checking = false;
    }
  }
}

/// Connecting Claude by its filled-in window: what is pressed there, and the
/// one button that opens it.
class ClaudePage extends ConsumerStatefulWidget {
  const ClaudePage({super.key});

  @override
  ConsumerState<ClaudePage> createState() => _ClaudePageState();
}

class _ClaudePageState extends ConsumerState<ClaudePage> with _Checking {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Held so that the list read before Claude opens is there to compare.
    ref.watch(aiConnectionsProvider);
    final steps = [
      (l10n.aiStepCheckAddress, const AddressPicture(), l10n.aiFilledNote),
      (l10n.aiStepConfirmAdd, null, null),
      (l10n.aiStepSignIn, const SignInPicture(), null),
      (l10n.aiStepOnceMore, null, null),
    ];
    return SettingsPage(
      title: l10n.aiConnectTitle('Claude'),
      children: [
        _Card(
          children: [
            _Words(
              l10n.aiClaudeWindow,
              style: AppType.bodyStrong,
              header: true,
            ),
            const SizedBox(height: AppSpace.s16),
            for (final (index, (words, picture, note)) in steps.indexed)
              _Step(
                number: index + 1,
                state: _StepState.listed,
                last: index == steps.length - 1,
                children: [
                  _Words(words),
                  ?picture,
                  if (note != null) _Note(note),
                ],
              ),
            if (missed) const _Missed(),
            const SizedBox(height: AppSpace.s16),
            AppButton(
              label: opened ? l10n.aiCheck : l10n.aiClaudeConnect,
              variant: AppButtonVariant.plainPrimary,
              size: AppButtonSize.settings,
              onPressed: opened
                  ? () => check(asked: true)
                  : () => openClaude(claudeConnectUrl),
            ),
            if (opened)
              AppButton(
                label: l10n.aiReopenClaude,
                variant: AppButtonVariant.accentText,
                onPressed: () => openClaude(claudeConnectUrl),
              ),
          ],
        ),
        Center(
          child: AppButton(
            label: l10n.aiByHandLink,
            variant: AppButtonVariant.link,
            onPressed: () async {
              final made = await Navigator.of(context).push(
                MaterialPageRoute<String>(builder: (_) => const _ByHandPage()),
              );
              if (made != null && context.mounted) {
                Navigator.of(context).pop(made);
              }
            },
          ),
        ),
      ],
    );
  }
}

/// Adding the server by hand, a step open at a time.
class _ByHandPage extends ConsumerStatefulWidget {
  const _ByHandPage();

  @override
  ConsumerState<_ByHandPage> createState() => _ByHandPageState();
}

class _ByHandPageState extends ConsumerState<_ByHandPage> with _Checking {
  var _now = 1;

  _StepState _state(int step) => step < _now
      ? _StepState.done
      : step == _now
      ? _StepState.open
      : _StepState.ahead;

  Widget _step(
    int number,
    String title,
    List<Widget> body, {
    bool last = false,
  }) {
    final state = _state(number);
    return _Step(
      number: number,
      state: state,
      last: last,
      onBack: state == _StepState.done
          ? () => setState(() => _now = number)
          : null,
      children: [
        _Words(
          title,
          style: state == _StepState.open
              ? AppType.bodyStrong
              : AppType.settingsRow,
          muted: state != _StepState.open,
          header: true,
        ),
        if (state == _StepState.open) ...body,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    ref.watch(aiConnectionsProvider);
    return SettingsPage(
      title: l10n.aiByHandTitle,
      children: [
        _Card(
          children: [
            _step(1, l10n.aiCopyStep, [
              const SizedBox(height: AppSpace.s8),
              AiAddress(mcpServerUrl.substring('https://'.length)),
              const SizedBox(height: AppSpace.s16),
              AppButton(
                label: l10n.aiCopyAddress,
                variant: AppButtonVariant.plainPrimary,
                size: AppButtonSize.settings,
                onPressed: () async {
                  await copyAddress(context, mcpServerUrl);
                  if (mounted) setState(() => _now = 2);
                },
              ),
            ]),
            _step(2, l10n.aiAddStep, [
              const SizedBox(height: AppSpace.s8),
              _Words(l10n.aiMenuPick),
              const MenuPicture(),
              const SizedBox(height: AppSpace.s16),
              _Words(l10n.aiPaste),
              const PastePicture(),
              _Note(l10n.aiWarningNote),
              const SizedBox(height: AppSpace.s16),
              _Words(l10n.aiStepConfirmAdd),
              const SizedBox(height: AppSpace.s16),
              AppButton(
                label: l10n.aiOpenClaude,
                variant: AppButtonVariant.plainPrimary,
                size: AppButtonSize.settings,
                onPressed: () async {
                  await openClaude(claudeConnectorsUrl);
                  if (mounted) setState(() => _now = 3);
                },
              ),
              _Note(l10n.aiIfMissing, centre: true),
            ]),
            _step(3, l10n.aiLoginStep, last: true, [
              const SizedBox(height: AppSpace.s4),
              _Words(l10n.aiLoginConnect),
              const SignInPicture(),
              const SizedBox(height: AppSpace.s16),
              _Words(l10n.aiStepOnceMore),
              if (missed) const _Missed(),
              const SizedBox(height: AppSpace.s16),
              AppButton(
                label: l10n.aiCheck,
                variant: AppButtonVariant.plainPrimary,
                size: AppButtonSize.settings,
                onPressed: () => check(asked: true),
              ),
            ]),
          ],
        ),
      ],
    );
  }
}

/// One surface of a page that is not rows.
class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SettingsGroup(
    children: [
      Padding(
        padding: const EdgeInsets.all(AppSpace.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ],
  );
}

enum _StepState {
  /// One of the things to press, all shown.
  listed,
  done,
  open,
  ahead,
}

/// A numbered step, joined by a line to the next.
class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.state,
    required this.last,
    required this.children,
    this.onBack,
  });

  final int number;
  final _StepState state;
  final bool last;
  final List<Widget> children;

  /// Opens a done step again.
  final VoidCallback? onBack;

  static const _mark = 28.0;
  static const _line = 2.0;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final filled = state == _StepState.done || state == _StepState.open;
    final mark = Container(
      width: _mark,
      height: _mark,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled ? colors.primary : colors.ground,
        shape: BoxShape.circle,
      ),
      child: state == _StepState.done
          ? AppIcon(AppGlyph.check, size: AppSpace.s16, color: colors.onPrimary)
          : Text(
              '$number',
              textScaler: TextScaler.noScaling,
              style: AppType.bodyStrong.copyWith(
                color: filled
                    ? colors.onPrimary
                    : state == _StepState.ahead
                    ? colors.muted
                    : colors.ink,
              ),
            ),
    );
    final row = Stack(
      children: [
        if (!last)
          Positioned(
            top: _mark,
            bottom: 0,
            left: (_mark - _line) / 2,
            width: _line,
            child: ColoredBox(
              color: state == _StepState.done
                  ? colors.primary
                  : colors.hairline,
            ),
          ),
        Padding(
          padding: EdgeInsets.only(bottom: last ? 0 : AppSpace.s20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpace.s12,
            children: [
              mark,
              Expanded(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: _mark),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: children,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
    return onBack == null
        ? row
        : Semantics(
            button: true,
            child: InkWell(onTap: onBack, child: row),
          );
  }
}

/// A sentence of a step. What stands between `**` is what is pressed, in bold.
class _Words extends StatelessWidget {
  const _Words(
    this.words, {
    this.style = AppType.body,
    this.muted = false,
    this.header = false,
  });

  final String words;
  final TextStyle style;
  final bool muted;
  final bool header;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final parts = words.split('**');
    return Semantics(
      header: header,
      child: Text.rich(
        TextSpan(
          children: [
            for (final (index, part) in parts.indexed)
              TextSpan(
                // Joined to the part before it where no space parts them.
                text: [
                  if (index > 0 &&
                      !part.startsWith(' ') &&
                      !parts[index - 1].endsWith(' ') &&
                      parts[index - 1].isNotEmpty)
                    '\u2060',
                  keepWords(part),
                ].join(),
                style: index.isOdd
                    ? const TextStyle(fontWeight: FontWeight.w700)
                    : null,
              ),
          ],
        ),
        semanticsLabel: parts.join(),
        style: style.copyWith(color: muted ? colors.muted : colors.ink),
      ),
    );
  }
}

/// A quiet line under a picture or a button.
class _Note extends StatelessWidget {
  const _Note(this.words, {this.centre = false});

  final String words;
  final bool centre;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpace.s8),
    child: Text(
      keepWords(words),
      semanticsLabel: words,
      textAlign: centre ? TextAlign.center : null,
      style: AppType.settingsNote.copyWith(color: AppColors.of(context).muted),
    ),
  );
}

/// That the check found no connection, said as it comes.
class _Missed extends StatelessWidget {
  const _Missed();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      margin: const EdgeInsets.only(top: AppSpace.s16),
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: colors.ground,
        borderRadius: BorderRadius.circular(AppRadius.settingsGroup),
      ),
      child: Semantics(
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpace.s8,
          children: [
            _Words(l10n.aiNotYet, style: AppType.settingsNote),
            _Words(l10n.aiAlreadyAdded, style: AppType.settingsNote),
          ],
        ),
      ),
    );
  }
}

/// An address to copy, as it is typed.
class AiAddress extends StatelessWidget {
  const AiAddress(this.address, {super.key});

  final String address;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final style = AppType.settingsNote.copyWith(color: colors.ink);
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: colors.ground,
        borderRadius: BorderRadius.circular(AppRadius.settingsGroup),
      ),
      // A host alone is shrunk to its line rather than broken in it.
      child: address.contains('/')
          ? Text(address, style: style)
          : FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(address, style: style),
            ),
    );
  }
}

/// Copies [address] and says so.
Future<void> copyAddress(BuildContext context, String address) async {
  final messenger = ScaffoldMessenger.of(context);
  final copied = AppLocalizations.of(context).aiAddressCopied;
  await Clipboard.setData(ClipboardData(text: address));
  messenger.showSnackBar(AppNotice(copied));
}
