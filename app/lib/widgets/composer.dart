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
    final hasText = c.text.trim().isNotEmpty;
    return Container(
      decoration: BoxDecoration(
        color: s.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.hero),
        border: Border.all(color: s.outlineVariant),
      ),
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PendingPhotos(
            photos: _photos,
            onRemove: (i) => setState(() => _photos.removeAt(i)),
          ),
          Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _PlusButton(
            key: const ValueKey('composer-plus'),
            visible: widget.onSendPhotos != null,
            onTap: _addPhoto,
          ),
          Expanded(
            child: TextField(
              controller: c,
              focusNode: widget.focusNode,
              minLines: 1,
              maxLines: widget.maxLines,
              textCapitalization: TextCapitalization.sentences,
              keyboardType: TextInputType.multiline,
              style: t.bodyLarge,
              decoration: InputDecoration(
                hintText: context.l10n.messageHint,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.fromLTRB(12, 11, 8, 11),
              ),
            ),
          ),
          _ActionButton(
            mode: widget.generating
                ? _Mode.stop
                : hasText || _photos.isNotEmpty || widget.onVoiceCall == null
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

/// Always in the tree (so the text field never moves and the keyboard stays
/// open); zero width when photos are off.
class _PlusButton extends StatelessWidget {
  const _PlusButton({super.key, required this.visible, required this.onTap});
  final bool visible;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox(width: 0, height: 44);
    final s = Theme.of(context).colorScheme;
    final en = Localizations.localeOf(context).languageCode == 'en';
    return SizedBox(
      width: 40,
      height: 44,
      child: IconButton(
        tooltip: en ? 'Add a photo' : 'ছবি যোগ করুন',
        onPressed: onTap,
        icon: HeroIcon(HeroIcons.plus, color: s.onSurfaceVariant),
      ),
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
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(photos[i], width: 64, height: 64, fit: BoxFit.cover),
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
    final (icon, tip, tap, gradient) = switch (mode) {
      _Mode.send => (HeroIcons.arrowUp, l10n.send, onSend, false),
      _Mode.stop => (HeroIcons.stopSolid, l10n.stopGenerating, onStop, false),
      _Mode.voice => (HeroCustom.waveform, l10n.startVoiceCall, onVoice, true),
    };
    final dark = Theme.of(context).brightness == Brightness.dark;
    final solid = dark ? Palette.greenBright : Palette.green;
    final onSolid = dark ? Accent.onGreenDark : Palette.white;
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
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: gradient ? null : solid,
                  gradient: gradient ? Brushes.primary : null,
                ),
                alignment: Alignment.center,
                child: AnimatedSwitcher(
                  duration: Motion.fade,
                  child: HeroIcon(
                    icon,
                    key: ValueKey(mode),
                    size: mode == _Mode.stop ? 18 : 22,
                    color: gradient ? Palette.white : onSolid,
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
