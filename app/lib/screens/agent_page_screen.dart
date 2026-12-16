import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_services.dart';
import '../models/agent.dart';
import '../theme/hero_icons.dart';
import '../theme/tokens.dart';
import '../widgets/agent_widgets.dart';
import '../widgets/components.dart';

/// The agent's own page, opened by tapping its name at the top of the chat:
/// who it is, call and message buttons, and its Apps, memory, files, work
/// and settings.
class AgentPageScreen extends StatelessWidget {
  const AgentPageScreen({
    super.key,
    required this.services,
    required this.agentId,
    required this.onOpenWork,
    this.onCall,
  });

  final AppServices services;
  final String agentId;
  final VoidCallback? onCall;

  /// Opens the agent work screen on a tab: 0 memory, 1 files, 2 reminders,
  /// 3 tasks, 4 skills.
  final void Function(int tab) onOpenWork;

  @override
  Widget build(BuildContext context) {
    final agent = agentById(agentId);
    final w = AgentText.of(context);
    final s = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: Listenable.merge([
        services.agents,
        services.sync,
        if (services.account != null) services.account!,
      ]),
      builder: (context, _) {
        final st = services.agents;
        final mem = st.memory
            .where((m) => m.shared || m.agent == agent.id)
            .length;
        final files = st.notes.where((n) => n.agent == agent.id).length;
        final tasks = st.tasks.where((x) => x.agent == agent.id).length;
        final running = st.tasks
            .where((x) => x.agent == agent.id && x.active)
            .length;
        final rem = st.reminders
            .where((r) => r.agent == agent.id && !r.done)
            .length;
        final skills = st.skills.where((k) => k.agent == agent.id).length;
        final signedIn = services.account?.signedIn ?? false;
        return Scaffold(
          appBar: AppBar(),
          body: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: Layout.maxWidthPage,
                ),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
                  children: [
                    Center(child: AgentAvatar(agent: agent, size: 96)),
                    const SizedBox(height: 12),
                    Text(
                      agent.nameFor(w.en),
                      textAlign: TextAlign.center,
                      style: t.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      agent.roleFor(w.en),
                      textAlign: TextAlign.center,
                      style: t.bodyMedium?.copyWith(color: s.onSurfaceVariant),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _RoundAction(
                          key: const ValueKey('agentpage-message'),
                          icon: HeroIcons.chatBubbleOvalLeft,
                          label: w.t('মেসেজ', 'Message'),
                          onTap: () => Navigator.of(context).pop(),
                        ),
                        if (onCall != null) ...[
                          const SizedBox(width: 28),
                          _RoundAction(
                            key: const ValueKey('agentpage-call'),
                            icon: HeroIcons.phone,
                            label: w.t('কল', 'Call'),
                            color: Palette.green,
                            onTap: () {
                              Navigator.of(context).pop();
                              onCall!();
                            },
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 24),
                    _Group(
                      children: [
                        _Row(
                          key: const ValueKey('agentpage-apps'),
                          icon: HeroIcons.squares2x2,
                          title: w.t('অ্যাপ', 'Apps'),
                          detail: w.t(
                            'Gmail, Calendar, Drive',
                            'Gmail, Calendar, Drive',
                          ),
                          onTap: () =>
                              _push(context, AppsScreen(services: services)),
                        ),
                        _Row(
                          icon: HeroIcons.key,
                          title: w.t('ভল্ট', 'Vault'),
                          detail: w.t('সংরক্ষিত লগইন', 'Saved logins'),
                          onTap: () =>
                              _push(context, VaultScreen(services: services)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _Group(
                      children: [
                        _Row(
                          icon: HeroIcons.sparkles,
                          title: w.memory,
                          count: mem,
                          onTap: () => onOpenWork(0),
                        ),
                        _Row(
                          icon: HeroIcons.documentText,
                          title: w.t('ফাইল ও নোট', 'Files and notes'),
                          count: files,
                          onTap: () => onOpenWork(1),
                        ),
                        _Row(
                          icon: HeroIcons.clock,
                          title: w.t(
                            'শিডিউল ও রিমাইন্ডার',
                            'Schedules and reminders',
                          ),
                          count: rem,
                          onTap: () => onOpenWork(2),
                        ),
                        _Row(
                          icon: HeroIcons.bolt,
                          title: w.tasks,
                          count: tasks,
                          detail: running > 0
                              ? w.t('$runningটি চলছে', '$running running')
                              : null,
                          onTap: () => onOpenWork(3),
                        ),
                        _Row(
                          icon: HeroIcons.lightBulb,
                          title: w.skills,
                          count: skills,
                          onTap: () => onOpenWork(4),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _Group(
                      children: [
                        _Row(
                          icon: HeroIcons.informationCircle,
                          title: w.t('নোটিফিকেশন', 'Notifications'),
                          detail: services.sync.pushOn
                              ? w.t('চালু', 'On')
                              : w.t('বন্ধ', 'Off'),
                          onTap: () =>
                              _push(context, PrivacyScreen(services: services)),
                        ),
                        _Row(
                          key: const ValueKey('agentpage-privacy'),
                          icon: HeroIcons.lockClosed,
                          title: w.t('গোপনীয়তা ও ডেটা', 'Privacy and data'),
                          onTap: () =>
                              _push(context, PrivacyScreen(services: services)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (!signedIn)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          w.t(
                            'সাইন ইন করলে মেমরি, ফাইল, রিমাইন্ডার ও কাজ সব ডিভাইসে এক থাকে, আর অ্যাপ বন্ধ থাকলেও রিমাইন্ডার বাজে।',
                            'Sign in to keep memory, files, reminders and tasks on every device, and to get reminders even when the app is closed.',
                          ),
                          textAlign: TextAlign.center,
                          style: t.bodySmall?.copyWith(
                            color: s.onSurfaceVariant,
                          ),
                        ),
                      )
                    else if (services.sync.lastSync != null)
                      Text(
                        w.t('সিঙ্ক হয়েছে', 'Synced'),
                        textAlign: TextAlign.center,
                        style: t.bodySmall?.copyWith(color: s.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

void _push(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });
  final HeroIconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(40),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Column(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: color ?? s.surfaceContainerHigh,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: HeroIcon(
                    icon,
                    color: color != null ? Colors.white : s.onSurface,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              ExcludeSemantics(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Material(
      color: s.surfaceContainerLow,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 56,
                color: s.outlineVariant.withValues(alpha: 0.6),
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    super.key,
    required this.icon,
    required this.title,
    this.detail,
    this.count,
    this.onTap,
    this.trailing,
  });
  final HeroIconData icon;
  final String title;
  final String? detail;
  final int? count;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return ListTile(
      minTileHeight: 56,
      leading: HeroIcon(icon, color: s.onSurface),
      title: Text(title, style: t.bodyLarge),
      subtitle: detail == null
          ? null
          : Text(
              detail!,
              style: t.bodySmall?.copyWith(color: s.onSurfaceVariant),
            ),
      trailing:
          trailing ??
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (count != null && count! > 0)
                Text(
                  '$count',
                  style: t.bodyMedium?.copyWith(color: s.onSurfaceVariant),
                ),
              const SizedBox(width: 4),
              HeroIcon(
                HeroIcons.chevronRight,
                size: 16,
                color: s.onSurfaceVariant,
              ),
            ],
          ),
      onTap: onTap,
    );
  }
}

Widget _needSignIn(BuildContext context, String what) {
  final w = AgentText.of(context);
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Text(
        w.t(
          '$what ব্যবহার করতে প্রথমে সাইন ইন করুন (মেনু → সাইন ইন)।',
          'Sign in first to use $what (menu → Sign in).',
        ),
        textAlign: TextAlign.center,
      ),
    ),
  );
}

// ---------------------------------------------------------------------- apps

class AppsScreen extends StatefulWidget {
  const AppsScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<AppsScreen> createState() => _AppsScreenState();
}

class _AppsScreenState extends State<AppsScreen> with WidgetsBindingObserver {
  Map<String, dynamic>? _g;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final a = widget.services.account;
    if (a == null || !a.signedIn) return;
    try {
      final j = await a.api('GET', '/v1/apps');
      if (mounted)
        setState(() => _g = (j['google'] as Map).cast<String, dynamic>());
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _connect(List<String> services) async {
    setState(() => _busy = true);
    try {
      final j = await widget.services.account!.api(
        'POST',
        '/v1/apps/google/start',
        {'services': services},
      );
      await launchUrl(
        Uri.parse('${j['url']}'),
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_self',
      );
    } catch (e) {
      if (mounted) showSnack(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnect() async {
    setState(() => _busy = true);
    try {
      await widget.services.account!.api(
        'POST',
        '/v1/apps/google/disconnect',
        {},
      );
      await _load();
    } catch (e) {
      if (mounted) showSnack(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = AgentText.of(context);
    final s = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final signedIn = widget.services.account?.signedIn ?? false;
    final g = _g;
    final have = (g?['services'] as List? ?? []).cast<String>();
    final configured = g?['configured'] == true;
    Widget app(String id, String name, HeroIconData icon, String what) {
      final on = have.contains(id);
      return _Row(
        key: ValueKey('app-$id'),
        icon: icon,
        title: name,
        detail: on
            ? w.t(
                'সংযুক্ত · ${g?['email'] ?? ''}',
                'Connected · ${g?['email'] ?? ''}',
              )
            : what,
        trailing: on
            ? const HeroIcon(HeroIcons.checkCircle, color: Palette.success)
            : TextButton(
                onPressed: _busy || !configured
                    ? null
                    : () => _connect({...have, id}.toList()),
                child: Text(w.t('সংযুক্ত করুন', 'Connect')),
              ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(w.t('অ্যাপ', 'Apps'))),
      body: !signedIn
          ? _needSignIn(context, w.t('অ্যাপ', 'apps'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  w.t(
                    'এজেন্টরা আপনার অ্যাপ থেকে পড়তে পারে। ইমেইল পাঠানো বা ইভেন্ট বানানোর আগে চ্যাটে একটি কার্ড আসে; আপনি অনুমোদন না করলে কিছুই যায় না।',
                    'Agents can read from your apps. Before an email is sent or an event is made, a card shows in the chat; nothing goes out until you approve it.',
                  ),
                  style: t.bodySmall?.copyWith(color: s.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                if (g != null && !configured)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      w.t(
                        'Google এখনো সার্ভারে চালু করা হয়নি।',
                        'Google is not set up on the server yet.',
                      ),
                      style: t.bodyMedium?.copyWith(color: Palette.error),
                    ),
                  ),
                if (_error != null && g == null)
                  Text(
                    _error!,
                    style: t.bodySmall?.copyWith(color: Palette.error),
                  ),
                _Group(
                  children: [
                    app(
                      'gmail',
                      'Gmail',
                      HeroIcons.envelope,
                      w.t(
                        'ইমেইল খোঁজা, পড়া, পাঠানো',
                        'Search, read and send email',
                      ),
                    ),
                    app(
                      'calendar',
                      'Google Calendar',
                      HeroIcons.clock,
                      w.t('ইভেন্ট দেখা ও বানানো', 'See and make events'),
                    ),
                    app(
                      'drive',
                      'Google Drive',
                      HeroIcons.rectangleStack,
                      w.t('ফাইল খোঁজা ও পড়া', 'Find and read files'),
                    ),
                  ],
                ),
                if (have.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  OutlineButton(
                    label: w.t('Google বিচ্ছিন্ন করুন', 'Disconnect Google'),
                    onPressed: _busy ? null : _disconnect,
                  ),
                ],
              ],
            ),
    );
  }
}

// --------------------------------------------------------------------- vault

class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  List<Map<String, dynamic>>? _list;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final a = widget.services.account;
    if (a == null || !a.signedIn) return;
    try {
      final j = await a.api('GET', '/v1/vault');
      if (mounted) {
        setState(
          () => _list = (j['logins'] as List)
              .whereType<Map>()
              .map((m) => m.cast<String, dynamic>())
              .toList(),
        );
      }
    } catch (e) {
      if (mounted) showSnack(context, '$e');
    }
  }

  Future<void> _edit([Map<String, dynamic>? e]) async {
    final w = AgentText.of(context);
    final site = TextEditingController(text: e?['site'] as String? ?? '');
    final user = TextEditingController(text: e?['username'] as String? ?? '');
    final pass = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          e == null
              ? w.t('নতুন লগইন', 'New login')
              : w.t('লগইন বদলান', 'Edit login'),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: site,
              decoration: InputDecoration(
                labelText: w.t('সাইট (example.com)', 'Site (example.com)'),
              ),
            ),
            TextField(
              controller: user,
              decoration: InputDecoration(
                labelText: w.t('ইউজারনেম বা ইমেইল', 'Username or email'),
              ),
            ),
            TextField(
              controller: pass,
              obscureText: true,
              decoration: InputDecoration(
                labelText: e == null
                    ? w.t('পাসওয়ার্ড', 'Password')
                    : w.t(
                        'নতুন পাসওয়ার্ড (ঐচ্ছিক)',
                        'New password (optional)',
                      ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(w.t('বাতিল', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(w.t('সংরক্ষণ', 'Save')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.services.account!.api('POST', '/v1/vault', {
        if (e != null) 'id': e['id'],
        'site': site.text,
        'username': user.text,
        if (pass.text.isNotEmpty) 'password': pass.text,
      });
      await _load();
    } catch (err) {
      if (mounted) showSnack(context, '$err');
    }
  }

  Future<void> _copy(Map<String, dynamic> e) async {
    final w = AgentText.of(context);
    try {
      final j = await widget.services.account!.api(
        'POST',
        '/v1/vault/${e['id']}/reveal',
        {},
      );
      await Clipboard.setData(ClipboardData(text: '${j['password']}'));
      if (mounted)
        showSnack(context, w.t('পাসওয়ার্ড কপি হয়েছে', 'Password copied'));
      // Clear the clipboard after a minute.
      Timer(
        const Duration(seconds: 60),
        () => Clipboard.setData(const ClipboardData(text: '')),
      );
    } catch (err) {
      if (mounted) showSnack(context, '$err');
    }
  }

  Future<void> _delete(Map<String, dynamic> e) async {
    try {
      await widget.services.account!.api(
        'POST',
        '/v1/vault/${e['id']}/delete',
        {},
      );
      await _load();
    } catch (err) {
      if (mounted) showSnack(context, '$err');
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = AgentText.of(context);
    final s = Theme.of(context).colorScheme;
    final signedIn = widget.services.account?.signedIn ?? false;
    final list = _list;
    return Scaffold(
      appBar: AppBar(title: Text(w.t('ভল্ট', 'Vault'))),
      floatingActionButton: signedIn
          ? FloatingActionButton.extended(
              onPressed: () => _edit(),
              icon: const HeroIcon(HeroIcons.plus),
              label: Text(w.t('লগইন যোগ', 'Add login')),
            )
          : null,
      body: !signedIn
          ? _needSignIn(context, w.t('ভল্ট', 'the vault'))
          : list == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                Text(
                  w.t(
                    'পাসওয়ার্ড এনক্রিপ্ট করে রাখা হয়। এজেন্টরা কখনো পাসওয়ার্ড দেখতে পায় না।',
                    'Passwords are stored encrypted. Agents never see them.',
                  ),
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: s.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 40),
                    child: Text(
                      w.t('এখনো কোনো লগইন নেই।', 'No logins yet.'),
                      textAlign: TextAlign.center,
                    ),
                  )
                else
                  _Group(
                    children: [
                      for (final e in list)
                        ListTile(
                          leading: HeroIcon(
                            HeroIcons.globeAlt,
                            color: s.onSurface,
                          ),
                          title: Text('${e['site']}'),
                          subtitle: Text('${e['username']}'),
                          onTap: () => _edit(e),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: w.t('পাসওয়ার্ড কপি', 'Copy password'),
                                icon: const HeroIcon(
                                  HeroIcons.clipboardDocument,
                                  size: 20,
                                ),
                                onPressed: () => _copy(e),
                              ),
                              IconButton(
                                tooltip: w.t('মুছুন', 'Delete'),
                                icon: const HeroIcon(HeroIcons.trash, size: 20),
                                onPressed: () => _delete(e),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
              ],
            ),
    );
  }
}

// ------------------------------------------------------------------- privacy

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key, required this.services});
  final AppServices services;

  @override
  Widget build(BuildContext context) {
    final w = AgentText.of(context);
    final s = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final sync = services.sync;
    return ListenableBuilder(
      listenable: Listenable.merge([
        sync,
        if (services.account != null) services.account!,
      ]),
      builder: (context, _) {
        final p = sync.privacy;
        final signedIn = services.account?.signedIn ?? false;
        Widget sw(
          String key,
          String title,
          String sub,
          bool v,
          void Function(bool) on,
        ) => SwitchListTile(
          key: ValueKey(key),
          title: Text(title),
          subtitle: Text(
            sub,
            style: t.bodySmall?.copyWith(color: s.onSurfaceVariant),
          ),
          value: v,
          onChanged: on,
        );
        return Scaffold(
          appBar: AppBar(
            title: Text(w.t('গোপনীয়তা ও ডেটা', 'Privacy and data')),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _Group(
                children: [
                  SwitchListTile(
                    key: const ValueKey('privacy-push'),
                    title: Text(w.t('নোটিফিকেশন', 'Notifications')),
                    subtitle: Text(
                      sync.pushSupported
                          ? w.t(
                              'রিমাইন্ডার, শেষ হওয়া কাজ ও এজেন্টের মেসেজ',
                              'Reminders, finished tasks and agent messages',
                            )
                          : w.t(
                              'এই ডিভাইসে ওয়েব নোটিফিকেশন নেই; অ্যাপ খোলা থাকলে রিমাইন্ডার বাজে',
                              'Not available here; reminders ring while the app is open',
                            ),
                      style: t.bodySmall?.copyWith(color: s.onSurfaceVariant),
                    ),
                    value: sync.pushOn,
                    onChanged: !sync.pushSupported
                        ? null
                        : (v) async {
                            if (v) {
                              final ok = await sync.enablePush();
                              if (!ok && context.mounted) {
                                showSnack(
                                  context,
                                  w.t(
                                    'ব্রাউজার অনুমতি দেয়নি',
                                    'The browser did not allow it',
                                  ),
                                );
                              }
                            } else {
                              await sync.disablePush();
                            }
                          },
                  ),
                  sw(
                    'privacy-proactive',
                    w.t(
                      'এজেন্ট নিজে থেকে মেসেজ দিক',
                      'Agents may message first',
                    ),
                    w.t(
                      'দিনে সর্বোচ্চ একটি ছোট মেসেজ',
                      'At most one short message a day',
                    ),
                    p.proactive,
                    (v) => sync.setPrivacy((x) => x.proactive = v),
                  ),
                  sw(
                    'privacy-tips',
                    w.t('টিপস', 'Tips'),
                    w.t(
                      'মাঝে মাঝে নতুন ফিচারের খোঁজ',
                      'Now and then, a feature you have not tried',
                    ),
                    p.tips,
                    (v) => sync.setPrivacy((x) => x.tips = v),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _Group(
                children: [
                  sw(
                    'privacy-memory',
                    w.t('মেমরি', 'Memory'),
                    w.t(
                      'এজেন্টরা আপনার বিষয়ে মনে রাখবে',
                      'Agents remember things about you',
                    ),
                    p.memoryOn,
                    (v) => sync.setPrivacy((x) => x.memoryOn = v),
                  ),
                  sw(
                    'privacy-improve',
                    w.t(
                      'Bangla AI উন্নত করতে ডেটা',
                      'Data to improve Bangla AI',
                    ),
                    w.t(
                      'আপনার কথোপকথন মডেল উন্নত করতে ব্যবহার করা যাবে। ডিফল্টে বন্ধ।',
                      'Your chats may be used to improve the models. Off by default.',
                    ),
                    p.improveModels,
                    (v) => sync.setPrivacy((x) => x.improveModels = v),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              if (signedIn)
                OutlineButton(
                  key: const ValueKey('privacy-delete-account'),
                  label: w.t('অ্যাকাউন্ট মুছে ফেলুন', 'Delete account'),
                  icon: HeroIcons.trash,
                  onPressed: () => _deleteAccount(context),
                ),
              const SizedBox(height: 8),
              Text(
                w.t(
                  'অ্যাকাউন্ট মুছলে প্রোফাইল, সিঙ্ক করা মেমরি, ফাইল, রিমাইন্ডার, সংযুক্ত অ্যাপ ও ভল্ট সব সার্ভার থেকে চিরতরে মুছে যায়। এই ডিভাইসের চ্যাট এই ডিভাইসেই থাকে।',
                  'Deleting the account removes your profile, synced memory, files, reminders, connected apps and vault from the server for good. Chats on this device stay on this device.',
                ),
                style: t.bodySmall?.copyWith(color: s.onSurfaceVariant),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final w = AgentText.of(context);
    final acc = services.account!;
    final hasPassword = acc.user?.hasPassword ?? true;
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(w.t('অ্যাকাউন্ট মুছবেন?', 'Delete your account?')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(w.t('এটি ফেরানো যাবে না।', 'This cannot be undone.')),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('delete-confirm-field'),
              controller: c,
              obscureText: hasPassword,
              decoration: InputDecoration(
                labelText: hasPassword
                    ? w.t('আপনার পাসওয়ার্ড', 'Your password')
                    : w.t('আপনার ইমেইল', 'Your email'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(w.t('বাতিল', 'Cancel')),
          ),
          FilledButton(
            key: const ValueKey('delete-confirm'),
            style: FilledButton.styleFrom(backgroundColor: Palette.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(w.t('মুছে ফেলুন', 'Delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await acc.deleteAccount(
        password: hasPassword ? c.text : '',
        email: hasPassword ? '' : c.text,
      );
      services.agents.forgetSync();
      if (context.mounted) {
        showSnack(
          context,
          w.t('অ্যাকাউন্ট মুছে ফেলা হয়েছে', 'Account deleted'),
        );
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
    } catch (e) {
      if (context.mounted) showSnack(context, '$e');
    }
  }
}
