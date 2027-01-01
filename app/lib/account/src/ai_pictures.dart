/// Small drawings of the places of Claude's screens that are pressed, each
/// with what to press ringed. The words over them say it, so no screen reader
/// is told of them.
library;

import 'package:flutter/material.dart';

import '../../design/theme.dart';
import '../../l10n/app_localizations.dart';
import 'ai_connections.dart';

/// How far a drawing's words grow with the text size: they are a likeness.
const _scale = 1.3;

class _Picture extends StatelessWidget {
  const _Picture({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return ExcludeSemantics(
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: _scale,
        child: Container(
          margin: const EdgeInsets.only(top: AppSpace.s8),
          padding: const EdgeInsets.all(AppSpace.s12),
          decoration: BoxDecoration(
            color: colors.ground,
            borderRadius: BorderRadius.circular(AppRadius.settingsGroup),
          ),
          child: DefaultTextStyle.merge(
            style: AppType.settingsNote.copyWith(color: colors.ink),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.s8,
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}

/// [child] inside the ring that marks what to press.
class _Ringed extends StatelessWidget {
  const _Ringed(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border.all(color: AppColors.of(context).primary, width: 2),
      borderRadius: BorderRadius.circular(AppSpace.s12),
    ),
    child: Padding(padding: const EdgeInsets.all(AppSpace.s4), child: child),
  );
}

/// One of Claude's dark buttons.
class _Button extends StatelessWidget {
  const _Button(this.words);

  final String words;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return _Ringed(
      Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.s12,
          vertical: AppSpace.s4,
        ),
        decoration: BoxDecoration(
          color: colors.ink,
          borderRadius: BorderRadius.circular(AppSpace.s8),
        ),
        child: Text(words, style: TextStyle(color: colors.surface)),
      ),
    );
  }
}

class _Surface extends StatelessWidget {
  const _Surface({required this.child, this.line = false});

  final Widget child;
  final bool line;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpace.s8),
      decoration: BoxDecoration(
        color: colors.surface,
        border: line ? Border.all(color: colors.hairline) : null,
        borderRadius: BorderRadius.circular(AppSpace.s8),
      ),
      child: child,
    );
  }
}

class _AddressField extends StatelessWidget {
  const _AddressField({this.hostStands = false});

  /// Whether the host is told apart from the rest.
  final bool hostStands;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final address = Uri.parse(mcpServerUrl);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.s4,
      children: [
        Text(
          AppLocalizations.of(context).aiPictureServerUrl,
          style: TextStyle(color: colors.muted),
        ),
        _Surface(
          line: true,
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: address.host,
                  style: hostStands
                      ? TextStyle(
                          color: colors.ink,
                          fontWeight: FontWeight.w700,
                        )
                      : null,
                ),
                TextSpan(text: address.path),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: hostStands ? colors.muted : colors.ink),
          ),
        ),
      ],
    );
  }
}

class _AtEnd extends StatelessWidget {
  const _AtEnd(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Align(alignment: Alignment.centerRight, child: child);
}

/// The filled-in window: the address and 계속.
class AddressPicture extends StatelessWidget {
  const AddressPicture({super.key});

  @override
  Widget build(BuildContext context) => _Picture(
    children: [
      const _AddressField(hostStands: true),
      _AtEnd(_Button(AppLocalizations.of(context).aiPictureContinue)),
    ],
  );
}

/// The connector not yet connected, with 연결.
class SignInPicture extends StatelessWidget {
  const SignInPicture({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _Picture(
      children: [
        _Surface(
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpace.s8,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(mcpConnectorName),
                  Text(
                    l10n.aiPictureNotConnected,
                    style: TextStyle(color: AppColors.of(context).muted),
                  ),
                ],
              ),
              _Button(l10n.aiPictureConnect),
            ],
          ),
        ),
      ],
    );
  }
}

/// 추가 and its menu, with the custom connector's entry.
class MenuPicture extends StatelessWidget {
  const MenuPicture({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _Picture(
      children: [
        _AtEnd(_Button(l10n.aiPictureAdd)),
        _AtEnd(
          _Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.all(AppSpace.s4),
                  child: Text(
                    l10n.aiPictureUpload,
                    style: TextStyle(color: AppColors.of(context).muted),
                  ),
                ),
                _Ringed(Text(l10n.aiPictureCustom)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The window opened by hand: the address, the yellow notice and 계속.
class PastePicture extends StatelessWidget {
  const PastePicture({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return _Picture(
      children: [
        const _AddressField(),
        Container(
          height: AppSpace.s24,
          decoration: BoxDecoration(
            color: colors.tintAmber,
            borderRadius: BorderRadius.circular(AppSpace.s8),
          ),
        ),
        _AtEnd(_Button(AppLocalizations.of(context).aiPictureContinue)),
      ],
    );
  }
}
