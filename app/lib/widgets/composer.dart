import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../services/account_store.dart' show chatPhoto;

import '../l10n/l10n.dart';
import '../theme/hero_icons.dart';
import '../theme/tokens.dart';
import 'components.dart';

/// The message box: a text field and one round button on the right that
/// sends, stops the reply, or starts a voice call when the box is empty.
class Composer extends StatefulWidget {
  const Composer({
    super.key,
    required this.controller,
    required this.generating,
    required this.onSend,
    required this.onStop,
    this.onVoiceCall,
    this.maxLines = 6,
    this.focusNode,
    this.onSendPhotos,
    this.agentName,
    this.onPickAgent,
    this.onTools,
    this.hint,
  });

  /// When set, a + button adds photos; they go with the next message.
  final void Function(String text, List<String> images)? onSendPhotos;

  final TextEditingController controller;
  final bool generating;
  final ValueChanged<String> onSend;
  final VoidCallback onStop;

  /// Null when the admin has voice off: the button is a send button.
  final VoidCallback? onVoiceCall;

  /// How tall the box may grow before it scrolls.
  final int maxLines;
  final FocusNode? focusNode;

  /// The agent's name on the agent button (bottom right, where chat apps
  /// keep their model menu), and what tapping it does.
  final String? agentName;
  final VoidCallback? onPickAgent;

  /// The tools button (model and options), when the admin allows a choice.
  final VoidCallback? onTools;

  /// The hint text; the default "message" hint when null.
  final String? hint;

  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> {
  TextEditingController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    c.addListener(_changed);
  }

  @override
  void didUpdateWidget(Composer old) {
    super.didUpdateWidget(old);
    if (old.controller != c) {
      old.controller.removeListener(_changed);
      c.addListener(_changed);
    }
  }

  @override
  void dispose() {
    c.removeListener(_changed);
    super.dispose();
  }

  void _changed() => setState(() {});

  final List<String> _photos = [];

  void _send() {
    final text = c.text.trim();
    if (text.isEmpty && _photos.isEmpty) return;
    c.clear();
    if (_photos.isNotEmpty && widget.onSendPhotos != null) {
      final p = List<String>.of(_photos);
      setState(_photos.clear);
      widget.onSendPhotos!(text, p);
      return;
    }
    widget.onSend(text);
  }

  Future<void> _addPhoto() async {
    final en = Localizations.localeOf(context).languageCode == 'en';
    final src = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const HeroIcon(HeroIcons.photo),
              title: Text(en ? 'Photo library' : 'গ্যালারি থেকে ছবি'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            ListTile(
              leading: const HeroIcon(HeroIcons.camera),
              title: Text(en ? 'Take a photo' : 'ছবি তুলুন'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (src == null) return;
    try {
      final f = await ImagePicker().pickImage(source: src, maxWidth: 2400);
      if (f == null) return;
      final url = chatPhoto(await f.readAsBytes());
      if (url == null || !mounted) return;
      setState(() {
        if (_photos.length < 3) _photos.add(url);
      });
    } catch (e) {
      debugPrint('Photo not added: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hasText = c.text.trim().isNotEmpty;
    // The box: white on paper (light), a lifted charcoal (dark), a hairline
    // border and a soft shadow. The text field always sits first, so its
    // place in the tree never changes and the keyboard stays open.
    return Container(
      decoration: BoxDecoration(
        color: dark ? Tone.night3 : Palette.white,
        borderRadius: BorderRadius.circular(Radii.hero),
        border: Border.all(
          color: dark ? Tone.nightLine : Tone.hairline,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.25 : 0.05),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PendingPhotos(
            photos: _photos,
            onRemove: (i) => setState(() => _photos.removeAt(i)),
          ),
          TextField(
            controller: c,
            focusNode: widget.focusNode,
            minLines: 1,
            maxLines: widget.maxLines,
            textCapitalization: TextCapitalization.sentences,
            keyboardType: TextInputType.multiline,
            style: t.bodyLarge,
            cursorColor: s.onSurface,
            decoration: InputDecoration(
              hintText: widget.hint ?? context.l10n.messageHint,
              hintStyle: t.bodyLarge?.copyWith(color: s.onSurfaceVariant),
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              isDense: true,
              contentPadding: const EdgeInsets.fromLTRB(6, 6, 6, 10),
            ),
          ),
          Row(
            children: [
              _PlusButton(
                key: const ValueKey('composer-plus'),
                visible: widget.onSendPhotos != null,
                onTap: _addPhoto,
              ),
              if (widget.onTools != null) ...[
                const SizedBox(width: 6),
                _SquareButton(
                  key: const ValueKey('composer-tools'),
                  icon: HeroCustom.sliders,
                  tooltip: Localizations.localeOf(context).languageCode == 'en'
                      ? 'Tools'
                      : 'টুল',
                  onTap: widget.onTools!,
                ),
              ],
              const Spacer(),
              if (widget.agentName != null)
                Flexible(
                  child: _AgentButton(
                    name: widget.agentName!,
                    onTap: widget.onPickAgent,
                  ),
                ),
              const SizedBox(width: 6),
              _ActionButton(
                mode: widget.generating
                    ? _Mode.stop
                    : hasText ||
                          _photos.isNotEmpty ||
                          widget.onVoiceCall == null
                    ? _Mode.send
                    : _Mode.voice,
                enabled:
                    widget.generating ||
                    hasText ||
                    _photos.isNotEmpty ||
                    widget.onVoiceCall != null,
                onSend: _send,
                onStop: widget.onStop,
                onVoice: widget.onVoiceCall ?? () {},
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A small outlined square icon button in the message box's bottom row.
class _SquareButton extends StatelessWidget {
  const _SquareButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });
  final HeroIconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.xs),
          side: BorderSide(color: s.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 32,
            height: 32,
            child: Center(
              child: HeroIcon(icon, size: 18, color: s.onSurfaceVariant),
            ),
          ),
        ),
      ),
    );
  }
}

/// The agent's name with a small chevron: the agent menu.
class _AgentButton extends StatelessWidget {
  const _AgentButton({required this.name, this.onTap});
  final String name;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return InkWell(
      key: const ValueKey('composer-agent'),
      borderRadius: BorderRadius.circular(Radii.xs),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.labelLarge?.copyWith(
                  color: s.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 3),
            HeroIcon(
              HeroIcons.chevronDown,
              size: 14,
              color: s.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

/// Always in the tree (so nothing around the text field moves); zero width
/// when photos are off.
class _PlusButton extends StatelessWidget {
  const _PlusButton({super.key, required this.visible, required this.onTap});
  final bool visible;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox(width: 0, height: 32);
    final en = Localizations.localeOf(context).languageCode == 'en';
    return _SquareButton(
      icon: HeroIcons.plus,
      tooltip: en ? 'Add a photo' : 'ছবি যোগ করুন',
      onTap: onTap,
    );
  }
}

class _PendingPhotos extends StatelessWidget {
  const _PendingPhotos({required this.photos, required this.onRemove});
  final List<String> photos;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    if (photos.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Wrap(
          spacing: 8,
          children: [
            for (var i = 0; i < photos.length; i++)
              Stack(
                clipBehavior: Clip.none,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(Radii.xs),
                    child: Image.network(
                      photos[i],
                      width: 64,
                      height: 64,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    right: -6,
                    top: -6,
                    child: GestureDetector(
                      onTap: () => onRemove(i),
                      child: const CircleAvatar(
                        radius: 11,
                        backgroundColor: Colors.black87,
                        child: Icon(Icons.close, size: 14, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

enum _Mode { send, stop, voice }

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.mode,
    required this.onSend,
    required this.onStop,
    required this.onVoice,
    this.enabled = true,
  });

  final _Mode mode;
  final bool enabled;
  final VoidCallback onSend;
  final VoidCallback onStop;
  final VoidCallback onVoice;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (icon, tip, tap, _) = switch (mode) {
      _Mode.send => (HeroCustom.send, l10n.send, onSend, false),
      _Mode.stop => (HeroIcons.stopSolid, l10n.stopGenerating, onStop, false),
      _Mode.voice => (HeroCustom.waveform, l10n.startVoiceCall, onVoice, true),
    };
    final s = Theme.of(context).colorScheme;
    // Send and stop: a clay rounded square. Voice (empty box): a quiet
    // outlined square with a waveform.
    final quiet = mode == _Mode.voice;
    final solid = mode == _Mode.stop ? s.onSurface : s.primary;
    final onSolid = mode == _Mode.stop ? s.surface : Palette.white;
    return Tooltip(
      message: tip,
      child: Pressable(
        child: Semantics(
          button: true,
          label: tip,
          child: GestureDetector(
            onTap: enabled ? tap : null,
            child: AnimatedOpacity(
              duration: Motion.fade,
              opacity: enabled ? 1 : 0.45,
              child: AnimatedContainer(
                duration: Motion.fade,
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(Radii.xs),
                  color: quiet ? s.surfaceContainerHigh : solid,
                ),
                alignment: Alignment.center,
                child: AnimatedSwitcher(
                  duration: Motion.fade,
                  child: HeroIcon(
                    icon,
                    key: ValueKey(mode),
                    size: mode == _Mode.stop ? 14 : 18,
                    color: quiet ? s.onSurface : onSolid,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
