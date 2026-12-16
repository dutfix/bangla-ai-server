import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../models/chat.dart';
import '../services/account_store.dart';
import '../services/chat_store.dart';
import '../theme/hero_icons.dart';
import '../theme/tokens.dart';
import 'agent_widgets.dart';
import 'account_widgets.dart';
import 'components.dart';
import 'message_tile.dart' show AssistantAvatar;

/// Chat history: new chat, search, chats grouped by day, rename and delete,
/// and links to Voices and Settings.
class ChatSidebar extends StatefulWidget {
  const ChatSidebar({
    super.key,
    required this.store,
    required this.currentId,
    required this.onNewChat,
    required this.onOpen,
    required this.onDeleted,
    required this.onSettings,
    this.onAgents,
    this.agentsBadge = 0,
    this.account,
    this.onAccount,
    this.onFiles,
    this.onCollapse,
  });

  final ChatStore store;
  final String? currentId;
  final VoidCallback onNewChat;
  final ValueChanged<Conversation> onOpen;
  final ValueChanged<Conversation> onDeleted;
  final VoidCallback onSettings;

  /// Opens the agents' page (memory, notes, reminders, tasks, skills).
  final VoidCallback? onAgents;

  /// Finished tasks the user has not opened yet.
  final int agentsBadge;

  /// The signed-in account (or null for signed out); shown above Settings.
  final AccountStore? account;

  /// Opens the profile (signed in) or the sign-in page (signed out).
  final VoidCallback? onAccount;

  /// Opens the saved files and pages (the notes tab of the agents' page).
  final VoidCallback? onFiles;

  /// Closes the drawer, or hides the fixed sidebar on wide screens.
  final VoidCallback? onCollapse;

  @override
  State<ChatSidebar> createState() => _ChatSidebarState();
}

class _ChatSidebarState extends State<ChatSidebar> {
  String _query = '';

  static String groupOf(DateTime d, DateTime now, AppLocalizations l10n) {
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = today.difference(day).inDays;
    if (diff <= 0) return l10n.groupToday;
    if (diff == 1) return l10n.groupYesterday;
    if (diff < 7) return l10n.groupPrevious7;
    if (diff < 30) return l10n.groupPrevious30;
    if (d.year == now.year) return l10n.monthNames.split(',')[d.month - 1];
    return localDigits('${d.year}', l10n.localeName);
  }

  Future<void> _rename(Conversation c) async {
    final name = await showTextDialog(
      context,
      title: context.l10n.renameChat,
      initial: c.title,
      confirm: context.l10n.rename,
    );
    if (name != null && name.trim().isNotEmpty) {
      widget.store.rename(c, name);
    }
  }

  Future<void> _delete(Conversation c) async {
    final ok = await showConfirmDialog(
      context,
      title: context.l10n.deleteChatTitle,
      body: context.l10n.deleteChatBody(chatTitle(c.title, context.l10n)),
      confirm: context.l10n.delete,
      destructive: true,
    );
    if (!ok) return;
    widget.store.delete(c);
    widget.onDeleted(c);
  }

  Future<void> _menu(Conversation c) async {
    final s = Theme.of(context).colorScheme;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                chatTitle(c.title, ctx.l10n),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
            ),
            SettingRow(
              icon: HeroIcons.pencil,
              accent: Accent.green,
              title: ctx.l10n.rename,
              showChevron: false,
              onTap: () => Navigator.pop(ctx, 'rename'),
            ),
            SettingRow(
              icon: HeroIcons.trash,
              accent: Accent.red,
              title: ctx.l10n.delete,
              titleColor: s.error,
              showChevron: false,
              onTap: () => Navigator.pop(ctx, 'delete'),
            ),
            const SizedBox(height: Space.sm),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'rename') await _rename(c);
    if (choice == 'delete') await _delete(c);
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Material(
      color: s.surfaceContainerLow,
      child: SafeArea(
        right: false,
        child: LayoutBuilder(
          builder: (context, box) {
            // On short screens (phones in landscape) everything scrolls
            // together instead of the links taking fixed space.
            final compact = box.maxHeight < 520;
            final footer = <Widget>[
              if (widget.account != null)
                ListenableBuilder(
                  listenable: widget.account!,
                  builder: (context, _) => _accountRow(widget.account),
                )
              else
                _accountRow(null),
            ];
            if (compact) {
              return ListenableBuilder(
                listenable: widget.store,
                builder: (context, _) => ListView(
                  children: [
                    ..._header(),
                    ..._items(s, t),
                    Divider(color: s.outlineVariant),
                    ...footer,
                  ],
                ),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ..._header(),
                Expanded(
                  child: ListenableBuilder(
                    listenable: widget.store,
                    builder: (context, _) => ListView(
                      padding: const EdgeInsets.only(bottom: Space.sm),
                      children: _items(s, t),
                    ),
                  ),
                ),
                Divider(color: s.outlineVariant),
                ...footer,
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _header() {
    final s = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final w = AgentText.of(context);
    return [
      // Brand row: the sidebar toggle and the name in the serif.
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 8, 8, 6),
        child: Row(
          children: [
            if (widget.onCollapse != null)
              IconButton(
                key: const ValueKey('sidebar-collapse'),
                tooltip: w.t('সাইডবার বন্ধ', 'Close sidebar'),
                onPressed: widget.onCollapse,
                icon: HeroIcon(
                  HeroCustom.panelLeft,
                  size: 20,
                  color: s.onSurfaceVariant,
                ),
              )
            else
              const SizedBox(width: 10),
            const SizedBox(width: 2),
            const AssistantAvatar(size: 24),
            const SizedBox(width: Space.sm),
            Expanded(
              child: Text(
                context.l10n.appName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.headlineSmall?.copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: Space.xs),
        child: SearchField(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          hint: context.l10n.searchChats,
          onChanged: (v) => setState(() => _query = v),
        ),
      ),
      _navRow(
        key: const ValueKey('sidebar-new-chat'),
        leading: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(color: s.primary, shape: BoxShape.circle),
          child: const Center(
            child: HeroIcon(HeroIcons.plus, size: 16, color: Palette.white),
          ),
        ),
        label: context.l10n.newChat,
        strong: true,
        onTap: widget.onNewChat,
      ),
      if (widget.onAgents != null)
        _navRow(
          key: const ValueKey('sidebar-agents'),
          icon: HeroCustom.folder,
          label: w.myAgents,
          badge: widget.agentsBadge,
          onTap: widget.onAgents!,
        ),
      if (widget.onFiles != null)
        _navRow(
          key: const ValueKey('sidebar-files'),
          icon: HeroCustom.shapes,
          label: w.t('ফাইল ও পাতা', 'Files & pages'),
          onTap: widget.onFiles!,
        ),
    ];
  }

  /// One link at the top of the sidebar: a line icon and a label.
  Widget _navRow({
    Key? key,
    HeroIconData? icon,
    Widget? leading,
    required String label,
    required VoidCallback onTap,
    bool strong = false,
    int badge = 0,
  }) {
    final s = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(Radii.tile),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          child: Row(
            children: [
              SizedBox(
                width: 26,
                height: 26,
                child: Center(
                  child:
                      leading ?? HeroIcon(icon!, size: 20, color: s.onSurface),
                ),
              ),
              const SizedBox(width: Space.m),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodyMedium?.copyWith(
                    fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
                    color: strong ? s.primary : s.onSurface,
                  ),
                ),
              ),
              if (badge > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: s.primary,
                    borderRadius: BorderRadius.circular(Radii.pill),
                  ),
                  child: Text(
                    localDigits('$badge', context.l10n.localeName),
                    style: t.labelSmall?.copyWith(color: Palette.white),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// The account at the foot of the sidebar; it opens a small menu with the
  /// profile (or sign-in) and Settings.
  Widget _accountRow(AccountStore? a) {
    final t = Theme.of(context).textTheme;
    final s = Theme.of(context).colorScheme;
    final w = AgentText.of(context);
    final u = (a != null && a.signedIn) ? a.user : null;
    final name = u == null
        ? context.l10n.sidebarSignIn
        : (u.name.isNotEmpty ? u.name : u.email);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
      child: InkWell(
        key: const ValueKey('sidebar-account'),
        borderRadius: BorderRadius.circular(Radii.tile),
        onTap: () => _accountMenu(u != null),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            children: [
              AccountAvatar(account: u, size: 32),
              const SizedBox(width: Space.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      style: t.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      u == null
                          ? context.l10n.sidebarSignInSub
                          : w.t('ফ্রি প্ল্যান', 'Free plan'),
                      style: t.bodySmall?.copyWith(color: s.onSurfaceVariant),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              HeroIcon(
                HeroIcons.chevronUp,
                size: 16,
                color: s.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _accountMenu(bool signedIn) async {
    final w = AgentText.of(context);
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.onAccount != null)
              SettingRow(
                key: const ValueKey('menu-account'),
                icon: HeroIcons.userCircle,
                accent: Accent.green,
                title: signedIn
                    ? w.t('প্রোফাইল', 'Profile')
                    : ctx.l10n.sidebarSignIn,
                showChevron: false,
                onTap: () => Navigator.pop(ctx, 'account'),
              ),
            SettingRow(
              key: const ValueKey('menu-settings'),
              icon: HeroIcons.cog6Tooth,
              accent: Accent.green,
              title: ctx.l10n.settings,
              showChevron: false,
              onTap: () => Navigator.pop(ctx, 'settings'),
            ),
            const SizedBox(height: Space.sm),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'account') widget.onAccount?.call();
    if (choice == 'settings') widget.onSettings();
  }

  List<Widget> _items(ColorScheme s, TextTheme t) {
    final hits = widget.store.search(_query);
    if (hits.isEmpty) {
      return [
        EmptyState(
          icon: _query.isEmpty
              ? HeroIcons.chatBubbleLeftRight
              : HeroIcons.magnifyingGlass,
          title: _query.isEmpty
              ? context.l10n.noChatsYet
              : context.l10n.noMatches,
          sub: _query.isEmpty
              ? context.l10n.chatsSavedHere
              : context.l10n.nothingMatches(_query),
        ),
      ];
    }
    final items = <Widget>[];
    String? group;
    for (final h in hits) {
      final g = _query.isEmpty
          ? AgentText.of(context).t('সাম্প্রতিক', 'Recents')
          : context.l10n.results;
      if (g != group) {
        group = g;
        items.add(SectionTitle(g, top: items.isEmpty ? 14 : 18));
      }
      items.add(_row(h, s, t));
    }
    return items;
  }

  Widget _row(ChatSearchHit h, ColorScheme s, TextTheme t) {
    final c = h.conversation;
    final selected = c.id == widget.currentId;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: Material(
        color: selected ? s.surfaceContainerHighest : Colors.transparent,
        borderRadius: BorderRadius.circular(Radii.tile),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => widget.onOpen(c),
          onLongPress: () => _menu(c),
          child: Padding(
            padding: const EdgeInsets.only(left: 10, top: 0, bottom: 0),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        chatTitle(c.title, context.l10n),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyMedium?.copyWith(color: s.onSurface),
                      ),
                      if (h.snippet != null)
                        Text(
                          h.snippet!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodySmall?.copyWith(
                            color: s.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: context.l10n.chatOptions,
                  icon: HeroIcon(
                    HeroIcons.ellipsisHorizontal,
                    size: 18,
                    color: s.onSurfaceVariant,
                  ),
                  onSelected: (v) {
                    if (v == 'rename') _rename(c);
                    if (v == 'delete') _delete(c);
                  },
                  itemBuilder: (ctx) => [
                    PopupMenuItem(
                      value: 'rename',
                      child: Row(
                        children: [
                          const HeroIcon(HeroIcons.pencil, size: 20),
                          const SizedBox(width: Space.ml),
                          Text(context.l10n.rename, style: t.bodyLarge),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          HeroIcon(HeroIcons.trash, size: 20, color: s.error),
                          const SizedBox(width: Space.ml),
                          Text(
                            context.l10n.delete,
                            style: t.bodyLarge?.copyWith(color: s.error),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Used by tests.
@visibleForTesting
String sidebarGroupOf(DateTime d, DateTime now, AppLocalizations l10n) =>
    _ChatSidebarState.groupOf(d, now, l10n);
