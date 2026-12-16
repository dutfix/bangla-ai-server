import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_services.dart';
import '../services/agent_store.dart';
import '../services/backend.dart';
import '../theme/hero_icons.dart';
import '../theme/tokens.dart';
import 'agent_widgets.dart';
import 'components.dart';
import 'markdown_view.dart';

/// Bangla first, English when the app is in English.
String tr(BuildContext context, String bn, String en) =>
    AgentText.of(context).en ? en : bn;

/// The app's services for the cards in the chat (set by the chat screen).
abstract final class ChatCards {
  static AppServices? services;
}

/// The cards under a reply: pictures, files and pages, approval cards and
/// code runs.
class MessageCards extends StatelessWidget {
  const MessageCards({super.key, required this.cards});
  final List<Map<String, dynamic>> cards;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final c in cards)
          Padding(
            padding: const EdgeInsets.only(top: Space.sm),
            child: switch (c['action']) {
              'image' => ImageCard(card: c),
              'artifact' => ArtifactCard(card: c),
              'approval' => ApprovalCard(card: c),
              'code_run' => CodeRunCard(card: c),
              _ => const SizedBox.shrink(),
            },
          ),
      ],
    );
  }
}

class _CardShell extends StatelessWidget {
  const _CardShell({required this.child, this.onTap, this.maxWidth = 340});
  final Widget child;
  final VoidCallback? onTap;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Material(
        color: s.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.card),
          side: BorderSide(color: s.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: child),
      ),
    );
  }
}

// ------------------------------------------------------------------ pictures

class ImageCard extends StatelessWidget {
  const ImageCard({super.key, required this.card});
  final Map<String, dynamic> card;

  @override
  Widget build(BuildContext context) {
    final url = '${card['url'] ?? ''}';
    final w = (card['width'] as num?)?.toDouble() ?? 1024;
    final h = (card['height'] as num?)?.toDouble() ?? 1024;
    return _CardShell(
      maxWidth: 300,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              ImageViewer(url: url, prompt: '${card['prompt'] ?? ''}'),
        ),
      ),
      child: AspectRatio(
        aspectRatio: w / h,
        child: Image.network(
          url,
          key: ValueKey('img-${card['id']}'),
          fit: BoxFit.cover,
          loadingBuilder: (c, child, p) => p == null
              ? child
              : const Center(child: CircularProgressIndicator(strokeWidth: 2)),
          errorBuilder: (c, e, st) => Center(
            child: HeroIcon(
              HeroIcons.photo,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class ImageViewer extends StatelessWidget {
  const ImageViewer({super.key, required this.url, this.prompt = ''});
  final String url;
  final String prompt;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: tr(context, 'ডাউনলোড', 'Download'),
            icon: const HeroIcon(HeroIcons.arrowDownTray, color: Colors.white),
            onPressed: () =>
                launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: InteractiveViewer(
              child: Center(child: Image.network(url, fit: BoxFit.contain)),
            ),
          ),
          if (prompt.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                prompt,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ files and pages

class ArtifactCard extends StatelessWidget {
  const ArtifactCard({super.key, required this.card});
  final Map<String, dynamic> card;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final page = card['kind'] == 'page';
    return _CardShell(
      onTap: () => openArtifact(context, '${card['id']}', fallback: card),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            // Artifact tile: a paper-coloured square with a line icon.
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: s.surfaceContainerLow,
                borderRadius: BorderRadius.circular(Radii.xs),
                border: Border.all(color: s.outlineVariant),
              ),
              child: HeroIcon(
                page ? HeroIcons.globeAlt : HeroIcons.documentText,
                color: s.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${card['title'] ?? ''}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    page
                        ? tr(
                            context,
                            'ওয়েব পেজ · খুলতে চাপুন',
                            'Web page · Tap to open',
                          )
                        : tr(
                            context,
                            'ডকুমেন্ট · খুলতে চাপুন',
                            'Document · Tap to open',
                          ),
                    style: t.bodySmall?.copyWith(color: s.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            HeroIcon(
              HeroIcons.chevronRight,
              size: 18,
              color: s.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens a file or page from Files (or, when it is not there, the card).
void openArtifact(
  BuildContext context,
  String id, {
  Map<String, dynamic>? fallback,
}) {
  final notes = ChatCards.services?.agents.notes ?? const <NoteItem>[];
  final n = notes.where((x) => x.id == id).firstOrNull;
  final title = n?.title ?? '${fallback?['title'] ?? ''}';
  final content = n?.content ?? '${fallback?['content'] ?? ''}';
  final kind = n?.kind ?? '${fallback?['kind'] ?? 'document'}';
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          ArtifactScreen(title: title, content: content, kind: kind),
    ),
  );
}

class ArtifactScreen extends StatefulWidget {
  const ArtifactScreen({
    super.key,
    required this.title,
    required this.content,
    required this.kind,
  });
  final String title;
  final String content;
  final String kind;

  @override
  State<ArtifactScreen> createState() => _ArtifactScreenState();
}

class _ArtifactScreenState extends State<ArtifactScreen> {
  String? _link;
  bool _busy = false;
  bool _source = false;

  bool get _page => widget.kind == 'page';

  Future<String?> _makeLink() async {
    if (_link != null) return _link;
    setState(() => _busy = true);
    try {
      final j = await Backend.postJson('/v1/share', {
        'kind': _page ? 'page' : 'document',
        'title': widget.title,
        'content': widget.content,
      }, device: ChatCards.services?.agents.deviceId ?? '');
      _link = '${j['url']}';
      return _link;
    } catch (e) {
      if (mounted)
        showSnack(
          context,
          tr(context, 'লিংক তৈরি হয়নি: $e', 'Could not make a link: $e'),
        );
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open() async {
    final l = await _makeLink();
    if (l == null) return;
    await launchUrl(Uri.parse(l), mode: LaunchMode.platformDefault);
  }

  Future<void> _share() async {
    final l = await _makeLink();
    if (l == null || !mounted) return;
    await Clipboard.setData(ClipboardData(text: l));
    if (mounted)
      showSnack(
        context,
        tr(context, 'শেয়ার লিংক কপি হয়েছে', 'Share link copied'),
      );
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.content));
    if (mounted) showSnack(context, tr(context, 'কপি হয়েছে', 'Copied'));
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: tr(context, 'কপি', 'Copy'),
            icon: const HeroIcon(HeroIcons.clipboardDocument),
            onPressed: _copy,
          ),
          IconButton(
            key: const ValueKey('artifact-share'),
            tooltip: tr(context, 'শেয়ার', 'Share'),
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const HeroIcon(HeroIcons.link),
            onPressed: _busy ? null : _share,
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Layout.maxWidthPage),
            child: _page && !_source
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: s.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Center(
                            child: HeroIcon(
                              HeroIcons.globeAlt,
                              color: s.onSurfaceVariant,
                              size: 34,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          widget.title,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 24),
                        PrimaryButton(
                          label: tr(context, 'পেজটি খুলুন', 'Open the page'),
                          icon: HeroIcons.arrowTopRightOnSquare,
                          onPressed: _busy ? null : _open,
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () => setState(() => _source = true),
                          child: Text(tr(context, 'কোড দেখুন', 'View code')),
                        ),
                      ],
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
                    child: _page
                        ? SelectableText(
                            widget.content,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 13,
                              color: s.onSurface,
                            ),
                          )
                        : MarkdownView(data: widget.content, selectable: true),
                  ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ approval cards

class ApprovalCard extends StatefulWidget {
  const ApprovalCard({super.key, required this.card});
  final Map<String, dynamic> card;

  @override
  State<ApprovalCard> createState() => _ApprovalCardState();
}

class _ApprovalCardState extends State<ApprovalCard> {
  bool _busy = false;

  String get _status => '${widget.card['status'] ?? 'pending'}';

  Future<void> _decide(String decision) async {
    final acc = ChatCards.services?.account;
    if (acc == null || !acc.signedIn) {
      showSnack(context, tr(context, 'প্রথমে সাইন ইন করুন', 'Sign in first'));
      return;
    }
    setState(() => _busy = true);
    try {
      final j = await acc.api('POST', '/v1/apps/actions/${widget.card['id']}', {
        'decision': decision,
      });
      final a = (j['action'] as Map).cast<String, dynamic>();
      widget.card['status'] = a['status'];
      if ((a['error'] as String? ?? '').isNotEmpty)
        widget.card['error'] = a['error'];
      ChatCards.services?.chat.store.changed(ChatCards.services!.chat.current!);
    } catch (e) {
      if (mounted) showSnack(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final c = (widget.card['card'] as Map? ?? {}).cast<String, dynamic>();
    final fields = (c['fields'] as List? ?? []).whereType<Map>();
    final content = '${c['content'] ?? ''}';
    final status = _status;
    return _CardShell(
      maxWidth: 380,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                HeroIcon(
                  '${c['app']}'.contains('Calendar')
                      ? HeroIcons.clock
                      : HeroIcons.envelope,
                  size: 18,
                  color: s.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${c['title'] ?? ''}',
                    style: t.labelLarge?.copyWith(color: s.primary),
                  ),
                ),
                Text(
                  '${c['app'] ?? ''}',
                  style: t.labelSmall?.copyWith(color: s.onSurfaceVariant),
                ),
              ],
            ),
            if ('${c['headline'] ?? ''}'.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('${c['headline']}', style: t.titleMedium),
            ],
            const SizedBox(height: 6),
            for (final f in fields)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${f['label']}: ',
                        style: t.bodySmall?.copyWith(color: s.onSurfaceVariant),
                      ),
                      TextSpan(text: '${f['value']}', style: t.bodySmall),
                    ],
                  ),
                ),
              ),
            if (content.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: s.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  content,
                  maxLines: 12,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodyMedium,
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (status == 'pending')
              Row(
                children: [
                  Expanded(
                    child: OutlineButton(
                      key: const ValueKey('approval-decline'),
                      label: tr(context, 'বাতিল', 'Decline'),
                      onPressed: _busy ? null : () => _decide('decline'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PrimaryButton(
                      key: const ValueKey('approval-approve'),
                      label: tr(context, 'অনুমোদন', 'Approve'),
                      icon: HeroIcons.check,
                      onPressed: _busy ? null : () => _decide('approve'),
                    ),
                  ),
                ],
              )
            else
              Row(
                children: [
                  HeroIcon(
                    status == 'done'
                        ? HeroIcons.checkCircle
                        : HeroIcons.xCircle,
                    size: 18,
                    color: status == 'done'
                        ? Palette.success
                        : s.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(switch (status) {
                      'done' => tr(context, 'সম্পন্ন হয়েছে', 'Done'),
                      'declined' => tr(context, 'বাতিল করা হয়েছে', 'Declined'),
                      'expired' => tr(context, 'মেয়াদ শেষ', 'Expired'),
                      'failed' => tr(
                        context,
                        'হয়নি: ${widget.card['error'] ?? ''}',
                        'Failed: ${widget.card['error'] ?? ''}',
                      ),
                      _ => status,
                    }, style: t.labelMedium),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ code runs

class CodeRunCard extends StatefulWidget {
  const CodeRunCard({super.key, required this.card});
  final Map<String, dynamic> card;

  @override
  State<CodeRunCard> createState() => _CodeRunCardState();
}

class _CodeRunCardState extends State<CodeRunCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final ok = widget.card['ok'] == true;
    final out = '${widget.card['stdout'] ?? ''}'.trim();
    final err = '${widget.card['error'] ?? ''}'.trim();
    const mono = TextStyle(
      fontFamily: 'monospace',
      fontSize: 12.5,
      height: 1.4,
    );
    return _CardShell(
      maxWidth: 420,
      onTap: () => setState(() => _open = !_open),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                HeroIcon(
                  HeroIcons.commandLine,
                  size: 18,
                  color: ok ? Palette.success : Palette.error,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${tr(context, 'কোড চালানো হয়েছে', 'Ran code')} · ${widget.card['language'] ?? ''}',
                    style: t.labelLarge,
                  ),
                ),
                HeroIcon(
                  _open ? HeroIcons.chevronUp : HeroIcons.chevronDown,
                  size: 16,
                  color: s.onSurfaceVariant,
                ),
              ],
            ),
            if (_open) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: s.surface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SelectableText(
                  '${widget.card['code'] ?? ''}',
                  style: mono,
                ),
              ),
            ],
            if (out.isNotEmpty || err.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F1A14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SelectableText(
                  [out, if (err.isNotEmpty) err].join('\n'),
                  maxLines: _open ? null : 6,
                  style: mono.copyWith(
                    color: err.isNotEmpty && out.isEmpty
                        ? const Color(0xFFFF8A8A)
                        : const Color(0xFFD7F5E6),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
