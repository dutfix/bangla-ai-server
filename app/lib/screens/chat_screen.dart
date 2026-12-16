import 'package:material_ui/material_ui.dart';

import 'dart:async';

import 'package:flutter/services.dart';

import '../app_services.dart';
import '../l10n/l10n.dart';
import '../services/settings_store.dart';
import '../services/speaker.dart';
import '../services/voice_setup.dart';
import '../models/agent.dart';
import '../models/chat.dart';
import '../services/agent_store.dart';
import '../theme/hero_icons.dart';
import '../theme/tokens.dart';
import '../widgets/agent_widgets.dart';
import '../widgets/chat_cards.dart';
import 'agent_page_screen.dart';
import '../widgets/components.dart';
import '../widgets/composer.dart';
import '../widgets/message_tile.dart';
import '../widgets/model_sheet.dart';
import '../widgets/sidebar.dart';
import 'agents_screen.dart';
import 'auth_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import 'voice_mode_screen.dart';

/// The main screen: chat history on the side (a drawer on phones, fixed at
/// 600dp and wider), the conversation, and the composer.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  final _scaffold = GlobalKey<ScaffoldState>();
  final _input = TextEditingController();
  final _focus = FocusNode();
  // Keeps the message box (and its open keyboard) alive if the layout
  // around it changes while the user types.
  final _composerKey = GlobalKey(debugLabel: 'composer');
  bool? _lastWide;
  double? _lastWidth;
  final _scroll = ScrollController();
  // Scroll state lives in notifiers so scrolling rebuilds only the jump
  // button and the divider, never the whole screen.
  final _showJump = ValueNotifier(false);
  final _scrolled = ValueNotifier(false);

  AppServices get sv => widget.services;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Fetch the admin's config (wakes the free server if it sleeps).
    unawaited(sv.settings.refreshRemote());
    unawaited(sv.speaker.init());
    // Reminders ring and background tasks are followed while the app runs.
    sv.agents.start();
    sv.agents.addListener(_onAgents);
    ChatCards.services = sv;
    unawaited(sv.sync.start());
    final account = sv.account;
    if (account != null) {
      // Finishes a Google sign-in that came back to the page, if any.
      unawaited(account.start());
      account.addListener(_checkAccount);
      sv.settings.addListener(_checkAccount);
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkAccount());
    }
    _scroll.addListener(() {
      // The list is reversed: offset 0 is the newest message.
      final jump = _scroll.hasClients && _scroll.offset > 400;
      final scrolled =
          _scroll.hasClients &&
          _scroll.position.maxScrollExtent - _scroll.offset > 1;
      _showJump.value = jump;
      _scrolled.value = scrolled;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(sv.settings.refreshRemote());
      unawaited(sv.agents.tick());
      unawaited(sv.agents.pollTasks());
    }
  }

  bool _ringOpen = false;

  /// Shows reminders that are ringing and tasks that just finished.
  void _onAgents() {
    if (!mounted) return;
    final a = sv.agents;
    final w = AgentText.of(context);
    while (a.justFinished.isNotEmpty) {
      final t = a.justFinished.removeAt(0);
      if (t.status == 'cancelled') continue;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            t.status == 'done' ? w.taskDone(t.title) : w.taskFailed(t.title),
          ),
          action: SnackBarAction(
            label: w.open,
            onPressed: () => _push(TaskScreen(store: a, task: t)),
          ),
          duration: const Duration(seconds: 8),
        ),
      );
    }
    // Messages agents sent on their own go into their thread.
    while (a.inbox.isNotEmpty) {
      final m = a.inbox.removeAt(0);
      sv.chat.receive('${m['agent'] ?? defaultAgentId}', '${m['text'] ?? ''}');
    }
    if (a.ringing.isNotEmpty && !_ringOpen) unawaited(_ring(a.ringing.first));
  }

  Future<void> _ring(Ringing r) async {
    _ringOpen = true;
    final w = AgentText.of(context);
    final agent = agentById(r.reminder.agent);
    unawaited(SystemSound.play(SystemSoundType.alert));
    unawaited(HapticFeedback.heavyImpact());
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: AgentAvatar(agent: agent, size: 44),
        title: Text(r.reminder.text),
        content: Text(
          [
            '${agent.nameFor(w.en)} · ${w.reminderNow}',
            if (r.taskId != null) w.taskStartedRoutine,
          ].join('\n\n'),
        ),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(w.ok)),
        ],
      ),
    );
    _ringOpen = false;
    sv.agents.dismiss(r);
  }

  void _openAgents({int tab = 0}) => _push(
    AgentsScreen(
      store: sv.agents,
      initialTab: tab,
      onChatWith: (id) {
        sv.chat.newChatWith(id);
        _input.clear();
      },
    ),
  );

  void _openAgentPage() => _push(
    AgentPageScreen(
      services: sv,
      agentId: sv.chat.agent.id,
      onCall: sv.settings.voiceEnabled ? _voiceCall : null,
      onOpenWork: (tab) => _openAgents(tab: tab),
    ),
  );

  bool _authOpen = false;

  /// Shows the sign-in page when it is needed: a Google sign-in is finishing
  /// or came back with an error, the admin requires accounts, or this is the
  /// first time the app opens (once; "Not now" skips it).
  void _checkAccount() {
    final a = sv.account;
    if (a == null || _authOpen || !mounted) return;
    final required = sv.settings.remote.requireSignIn;
    final show =
        a.googleBusy ||
        a.pendingError != null ||
        (!a.signedIn && (required || !a.introSeen));
    if (!show) return;
    _authOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) {
        _authOpen = false;
        return;
      }
      _focus.unfocus();
      await Navigator.of(context).push(
        MaterialPageRoute<bool>(
          fullscreenDialog: true,
          builder: (_) => AuthScreen(
            services: sv,
            required: required,
            mode: a.introSeen ? AuthMode.signIn : AuthMode.signUp,
          ),
        ),
      );
      _authOpen = false;
      if (mounted && !a.signedIn && sv.settings.remote.requireSignIn) {
        // Still required and not signed in (for example, the page was closed
        // by the system back gesture): show it again.
        _checkAccount();
      } else if (mounted &&
          a.signedIn &&
          a.justCreated &&
          a.user?.emailVerified == true) {
        a.justCreated = false;
        showSnack(context, context.l10n.welcomeName(a.user!.name));
      }
    });
  }

  @override
  void dispose() {
    sv.agents.removeListener(_onAgents);
    sv.sync.dispose();
    sv.account?.removeListener(_checkAccount);
    sv.settings.removeListener(_checkAccount);
    WidgetsBinding.instance.removeObserver(this);
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    _showJump.dispose();
    _scrolled.dispose();
    super.dispose();
  }

  /// The chat history stays open beside the chat on tablets and unfolded
  /// foldables. A phone on its side is wide but short, so it keeps the
  /// drawer and gives the chat the whole width.
  ///
  /// While the message box has focus the layout is kept as it is: the
  /// keyboard makes the screen shorter (on the web the whole page shrinks),
  /// and switching layouts then would close the keyboard mid-typing.
  bool get _wide {
    final size = MediaQuery.sizeOf(context);
    final wide =
        size.width >= Layout.railBreakpoint &&
        (size.height >= Layout.railMinHeight ||
            size.width >= Layout.railAlwaysWidth);
    final last = _lastWide;
    // Only a width change (rotation, split screen) may switch it now.
    if (last != null && _focus.hasFocus && size.width == _lastWidth) {
      return last;
    }
    _lastWidth = size.width;
    return _lastWide = wide;
  }

  void _closeDrawer() {
    if (_scaffold.currentState?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
  }

  void _newChat() {
    sv.readAloud.stop();
    sv.chat.newChat();
    _input.clear();
    _closeDrawer();
  }

  void _open(Conversation c) {
    sv.readAloud.stop();
    sv.chat.open(c);
    _closeDrawer();
    _jumpToEnd();
  }

  void _jumpToEnd() {
    if (_scroll.hasClients) {
      _scroll.animateTo(0, duration: Motion.fade, curve: Curves.easeOut);
    }
  }

  Future<void> _push(Widget page) async {
    _closeDrawer();
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
  }

  void _send(String text) {
    sv.readAloud.stop();
    sv.chat.send(text);
    _jumpToEnd();
  }

  Future<void> _voiceCall() async {
    _focus.unfocus();
    await sv.readAloud.stop();
    sv.chat.stop();
    if (!mounted) return;
    if (!sv.settings.isConfigured) {
      final r = sv.settings.remote;
      showSnack(
        context,
        r.disabledMessage.isNotEmpty
            ? r.disabledMessage
            : context.l10n.appDisabled,
      );
      return;
    }
    if (!sv.settings.voiceEnabled) {
      showSnack(context, context.l10n.voiceOff);
      return;
    }
    if (!sv.settings.cloudVoice && (!await _voiceSetupCheck() || !mounted)) {
      return;
    }
    await Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 280),
        reverseTransitionDuration: const Duration(milliseconds: 200),
        pageBuilder: (_, _, _) => VoiceModeScreen(services: sv),
        transitionsBuilder: (context, a, _, child) {
          final curved = CurvedAnimation(parent: a, curve: Curves.easeOut);
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween(
                begin: Motion.screenEnterScaleFrom,
                end: 1.0,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
    _jumpToEnd();
  }

  Future<void> _speak(ChatMessage m) async {
    if (sv.readAloud.isReading(m.id)) {
      await sv.readAloud.stop();
      return;
    }
    try {
      await sv.readAloud.read(m.id, m.text);
    } catch (e) {
      if (!mounted) return;
      showSnack(
        context,
        context.l10n.couldNotReadAloud(
          e.toString().replaceFirst('Exception: ', ''),
        ),
      );
    }
  }

  Widget? _serverBanner(BuildContext context) {
    final st = sv.settings;
    final l = context.l10n;
    if (!st.remote.enabled) {
      return _Banner(
        text: st.remote.disabledMessage.isNotEmpty
            ? st.remote.disabledMessage
            : l.appDisabled,
        icon: HeroIcons.handRaised,
        accent: Accent.amber,
        onRetry: st.refreshRemote,
      );
    }
    return switch (st.serverState) {
      ServerState.waking => _Banner(
        text: l.serverWaking,
        icon: HeroIcons.clock,
        accent: Accent.teal,
        busy: true,
      ),
      ServerState.offline => _Banner(
        text: l.serverOffline,
        icon: HeroIcons.signal,
        accent: Accent.red,
        onRetry: st.refreshRemote,
      ),
      _ => null,
    };
  }

  /// Before the first call: offer to install Google's Bangla voice when the
  /// phone lacks it. Asked once; the call goes ahead either way.
  Future<bool> _voiceSetupCheck() async {
    final st = sv.settings;
    if (st.voiceSetupPrompted) return true;
    await sv.speaker.init();
    final setup = sv.speaker.setup;
    if (setup == VoiceSetup.ready || !mounted) return true;
    await st.markVoiceSetupPrompted();
    if (!mounted) return true;
    final l = context.l10n;
    final noGoogle = setup == VoiceSetup.noGoogleEngine;
    final fix = await showConfirmDialog(
      context,
      title: noGoogle ? l.setupNoGoogleTitle : l.setupNoBanglaTitle,
      body: noGoogle ? l.setupNoGoogleBody : l.setupNoBanglaBody,
      confirm: noGoogle ? l.setupNoGoogleButton : l.setupNoBanglaButton,
    );
    if (!fix) return true;
    final ok = await VoiceSetupFix.open(setup);
    if (!ok && mounted) showSnack(context, l.setupCouldNotOpen);
    return false;
  }

  /// Profile when signed in, else the sign-in page.
  /// The signed-in user's first name for the greeting, else empty.
  String _firstName() {
    final a = sv.account;
    final u = (a != null && a.signedIn) ? a.user : null;
    if (u == null) return '';
    final n = u.name.trim();
    return n.isEmpty ? '' : n.split(RegExp(r'\s+')).first;
  }

  /// The agent menu in the message box, where other apps put the model
  /// choice. On a new chat it switches the agent; in a chat it starts a new
  /// chat with the chosen one.
  Future<void> _pickAgent(BuildContext context) async {
    final id = await showAgentSheet(
      context,
      selected: sv.chat.agent.id,
      inChat: sv.chat.messages.isNotEmpty,
      onModel: hasModelChoice(sv.settings)
          ? () => showModelSheet(context, sv.settings)
          : null,
    );
    if (id == null || !mounted) return;
    if (id == sv.chat.agent.id && sv.chat.messages.isNotEmpty) return;
    sv.chat.newChatWith(id);
  }

  void _openAccount() {
    final a = sv.account;
    if (a == null) return;
    _push(a.signedIn ? ProfileScreen(services: sv) : AuthScreen(services: sv));
  }

  Widget _sidebar() => ListenableBuilder(
    listenable: Listenable.merge([sv.chat, sv.agents]),
    builder: (context, _) => ChatSidebar(
      store: sv.chats,
      currentId: sv.chat.current?.id,
      onNewChat: _newChat,
      onOpen: _open,
      onDeleted: sv.chat.forget,
      onSettings: () => _push(SettingsScreen(services: sv)),
      onAgents: _openAgents,
      agentsBadge: sv.agents.unseenTasks,
      account: sv.account,
      onAccount: _openAccount,
      onFiles: () => _openAgents(tab: 1),
      onCollapse: _wide ? () => setState(() => _sidebarOpen = false) : null,
    ),
  );

  /// Whether the fixed sidebar is showing on wide screens.
  bool _sidebarOpen = true;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final wide = _wide;
    final body = _chatBody(context, wide);
    return Scaffold(
      key: _scaffold,
      backgroundColor: s.surface,
      resizeToAvoidBottomInset: true,
      drawer: wide ? null : Drawer(child: _sidebar()),
      drawerEdgeDragWidth: 40,
      body: wide
          ? Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  width: _sidebarOpen ? Layout.sidebarWidth + 1 : 0,
                  child: ClipRect(
                    child: OverflowBox(
                      alignment: Alignment.centerLeft,
                      minWidth: Layout.sidebarWidth + 1,
                      maxWidth: Layout.sidebarWidth + 1,
                      child: Row(
                        children: [
                          SizedBox(
                            width: Layout.sidebarWidth,
                            child: _sidebar(),
                          ),
                          VerticalDivider(width: 1, color: s.outlineVariant),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(child: body),
              ],
            )
          : body,
    );
  }

  Widget _chatBody(BuildContext context, bool wide) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        sv.chat,
        sv.settings,
        sv.readAloud,
        sv.agents,
        ?sv.account,
      ]),
      builder: (context, _) {
        return LayoutBuilder(
          builder: (context, box) => _chatColumn(context, wide, box.maxHeight),
        );
      },
    );
  }

  Widget _chatColumn(BuildContext context, bool wide, double height) {
    final s = Theme.of(context).colorScheme;
    final chat = sv.chat;
    final empty = chat.messages.isEmpty;
    // [height] is what the Scaffold leaves the chat, keyboard already
    // taken off; the system bars come off here.
    final mq = MediaQuery.of(context);
    final room = height - mq.padding.vertical;
    final cramped = room < 460;
    // Always the same MediaQuery wrapper, cramped or not: when the keyboard
    // opens the chat gets shorter and turns cramped, and a wrapper that only
    // appeared then would rebuild the message box and close the keyboard.
    Widget chrome(Widget child) => MediaQuery(
      data: cramped
          ? mq.copyWith(textScaler: mq.textScaler.clamp(maxScaleFactor: 1.3))
          : mq,
      child: child,
    );
    return Column(
      children: [
        chrome(
          SafeArea(
            bottom: false,
            left: !wide,
            child: _TopBar(
              wide: wide && _sidebarOpen,
              onShowSidebar: wide && !_sidebarOpen
                  ? () => setState(() => _sidebarOpen = true)
                  : null,
              model: hasModelChoice(sv.settings)
                  ? modelLabel(sv.settings.model, context.l10n)
                  : null,
              title: chat.current?.title,
              agent: chat.agent,
              tasksBadge: sv.agents.unseenTasks,
              onAgents: _openAgents,
              onAgentPage: _openAgentPage,
              onCall: sv.settings.voiceEnabled ? _voiceCall : null,
              onMenu: () => _scaffold.currentState?.openDrawer(),
              onModel: hasModelChoice(sv.settings)
                  ? () => showModelSheet(context, sv.settings)
                  : null,
              onNewChat: empty ? null : _newChat,
            ),
          ),
        ),
        ValueListenableBuilder(
          valueListenable: _scrolled,
          builder: (context, scrolled, child) => AnimatedOpacity(
            opacity: scrolled && !empty ? 1 : 0,
            duration: const Duration(milliseconds: 120),
            child: child,
          ),
          child: Divider(color: s.outlineVariant),
        ),
        Expanded(
          child: empty
              ? _Welcome(
                  agent: chat.agent,
                  name: _firstName(),
                  onSuggestion: (text) {
                    _input.text = text;
                    _input.selection = TextSelection.collapsed(
                      offset: text.length,
                    );
                    _focus.requestFocus();
                  },
                )
              : Stack(
                  children: [
                    _messageList(context),
                    ValueListenableBuilder(
                      valueListenable: _showJump,
                      builder: (context, show, child) =>
                          show ? child! : const SizedBox.shrink(),
                      child: Positioned(
                        bottom: 12,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Material(
                            color: s.surfaceContainer,
                            shape: CircleBorder(
                              side: BorderSide(color: s.outlineVariant),
                            ),
                            child: IconButton(
                              tooltip: context.l10n.jumpToLatest,
                              onPressed: _jumpToEnd,
                              icon: const HeroIcon(HeroIcons.arrowDown),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
        // Banners and the message box never take more than 60% of the
        // height; past that they scroll, so the column cannot overflow.
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: room * 0.6),
          child: SingleChildScrollView(
            reverse: true,
            physics: const ClampingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ?_serverBanner(context),
                if (chat.notice != null)
                  _Notice(
                    text: chat.notice!,
                    onSettings: () => _push(SettingsScreen(services: sv)),
                  ),
                chrome(
                  SafeArea(
                    top: false,
                    left: !wide,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: Layout.maxWidthPage,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                          child: Composer(
                            key: _composerKey,
                            controller: _input,
                            focusNode: _focus,
                            generating: chat.generating,
                            onSend: _send,
                            onSendPhotos: (text, images) {
                              sv.readAloud.stop();
                              sv.chat.send(text, images: images);
                              _jumpToEnd();
                            },
                            onStop: chat.stop,
                            onVoiceCall: sv.settings.voiceEnabled
                                ? _voiceCall
                                : null,
                            agentName: chat.agent.nameFor(
                              AgentText.of(context).en,
                            ),
                            onPickAgent: () => _pickAgent(context),
                            onTools: hasModelChoice(sv.settings)
                                ? () => showModelSheet(context, sv.settings)
                                : null,
                            hint: empty
                                ? null
                                : AgentText.of(context).t(
                                    '${chat.agent.nameFor(false)}-কে উত্তর দিন…',
                                    'Reply to ${chat.agent.nameFor(true)}…',
                                  ),
                            maxLines: room < 300 ? 2 : (cramped ? 3 : 6),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _messageList(BuildContext context) {
    final chat = sv.chat;
    final list = chat.messages;
    final lastReply = list.lastWhere(
      (m) => !m.isUser,
      orElse: () => ChatMessage(role: Role.user),
    );
    final busy = chat.generating || sv.call.inCall;
    return ListView.builder(
      controller: _scroll,
      reverse: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(top: 8, bottom: 16),
      itemCount: list.length,
      itemBuilder: (context, i) {
        final m = list[list.length - 1 - i];
        Widget tile() => MessageTile(
          key: ValueKey(m.id),
          message: m,
          streaming:
              identical(chat.streaming, m) ||
              (sv.call.inCall && identical(sv.call.lastReply, m)),
          isLastReply: identical(m, lastReply) && m == list.last,
          reading: sv.readAloud.isReading(m.id),
          busy: busy,
          onRegenerate: () => chat.regenerate(m),
          onEdit: (text) => chat.editAndResend(m, text),
          onSpeak: sv.settings.voiceEnabled ? () => _speak(m) : null,
        );
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Layout.maxWidthPage),
            // Only the newest message can still be growing: it alone
            // rebuilds as a reply streams in.
            child: i == 0
                ? ListenableBuilder(
                    listenable: chat.replyTicks,
                    builder: (context, _) => tile(),
                  )
                : tile(),
          ),
        );
      },
    );
  }
}

/// The top bar: the menu on the left, the chat's title in the middle (or
/// the agent's name on a new chat), new chat on the right.
class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.wide,
    required this.model,
    required this.title,
    required this.onMenu,
    required this.onModel,
    required this.onNewChat,
    required this.agent,
    required this.onAgents,
    this.onAgentPage,
    this.onCall,
    this.onShowSidebar,
    this.tasksBadge = 0,
  });

  final bool wide;
  final Agent agent;
  final VoidCallback onAgents;
  final int tasksBadge;

  /// Tapping the title opens the agent's page (Apps, memory, privacy).
  final VoidCallback? onAgentPage;

  /// The call, when voice is on (the button itself is in the message box).
  final VoidCallback? onCall;

  /// Shows the hidden sidebar again on wide screens.
  final VoidCallback? onShowSidebar;

  /// The model's display name, or null when users get no model picker.
  final String? model;
  final String? title;
  final VoidCallback onMenu;
  final VoidCallback? onModel;
  final VoidCallback? onNewChat;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final w = AgentText.of(context);
    final hasTitle = title != null && title!.isNotEmpty;
    final label = hasTitle ? title! : agent.nameFor(w.en);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          children: [
            if (onShowSidebar != null)
              IconButton(
                key: const ValueKey('sidebar-expand'),
                tooltip: context.l10n.chats,
                onPressed: onShowSidebar,
                icon: HeroIcon(HeroCustom.panelLeft, color: s.onSurfaceVariant),
              )
            else if (!wide)
              IconButton(
                tooltip: context.l10n.chats,
                onPressed: onMenu,
                icon: const HeroIcon(HeroCustom.menu),
              )
            else
              const SizedBox(width: 8),
            Expanded(
              child: Align(
                alignment: wide ? Alignment.centerLeft : Alignment.center,
                child: Semantics(
                  button: true,
                  label:
                      '$label, ${w.t('এজেন্টের পাতা খুলুন', 'open agent page')}',
                  child: InkWell(
                    key: const ValueKey('agent-title'),
                    borderRadius: BorderRadius.circular(Radii.tile),
                    onTap: onAgentPage ?? onAgents,
                    onLongPress: onModel,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textScaler: MediaQuery.textScalerOf(context)
                                  .clamp(maxScaleFactor: 1.3),
                              style: t.titleSmall?.copyWith(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          HeroIcon(
                            HeroIcons.chevronDown,
                            size: 14,
                            color: s.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              key: const ValueKey('open-agents'),
              tooltip: w.myAgents,
              onPressed: onAgents,
              icon: Badge(
                isLabelVisible: tasksBadge > 0,
                backgroundColor: s.primary,
                label: Text('$tasksBadge'),
                child: HeroIcon(HeroCustom.folder, color: s.onSurface),
              ),
            ),
            IconButton(
              tooltip: context.l10n.newChat,
              onPressed: onNewChat,
              icon: HeroIcon(
                HeroIcons.pencilSquare,
                color: onNewChat == null
                    ? s.onSurfaceVariant.withValues(alpha: 0.4)
                    : s.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A new chat: the tiger mark and a greeting in the serif, with a few
/// starters as outlined pills underneath.
class _Welcome extends StatelessWidget {
  const _Welcome({
    required this.agent,
    required this.name,
    required this.onSuggestion,
  });

  final Agent agent;

  /// The user's first name, or empty when signed out.
  final String name;
  final ValueChanged<String> onSuggestion;

  static String greeting(AgentText w, DateTime now) {
    final h = now.hour;
    if (h >= 5 && h < 12) return w.t('সুপ্রভাত', 'Good morning');
    if (h >= 12 && h < 17) return w.t('শুভ অপরাহ্ন', 'Good afternoon');
    if (h >= 17 && h < 21) return w.t('শুভ সন্ধ্যা', 'Good evening');
    return w.t('শুভ রাত্রি', 'Hello, night owl');
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final w = AgentText.of(context);
    final suggestions = agent.suggestionsFor(w.en);
    final hello = greeting(w, DateTime.now());
    final line = name.isEmpty ? hello : '$hello, $name';
    final narrow = MediaQuery.sizeOf(context).width < 480;
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Layout.maxWidthPage),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.xxl,
                  vertical: Space.gutter,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (narrow) ...[
                      const Center(child: AssistantAvatar(size: 44)),
                      const SizedBox(height: Space.gutter),
                      Text(
                        line,
                        key: const ValueKey('welcome-greeting'),
                        textAlign: TextAlign.center,
                        style: t.displaySmall?.copyWith(fontSize: 28),
                      ),
                    ] else
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const AssistantAvatar(size: 40),
                          const SizedBox(width: Space.ml),
                          Flexible(
                            child: Text(
                              line,
                              key: const ValueKey('welcome-greeting'),
                              textAlign: TextAlign.center,
                              style: t.displaySmall,
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: Space.sm),
                    Text(
                      w.t(
                        '${agent.nameFor(false)} · ${agent.roleFor(false)}',
                        '${agent.nameFor(true)} · ${agent.roleFor(true)}',
                      ),
                      textAlign: TextAlign.center,
                      style: t.bodyMedium?.copyWith(color: s.onSurfaceVariant),
                    ),
                    const SizedBox(height: Space.xxl),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: Space.sm,
                      runSpacing: Space.sm,
                      children: [
                        for (final text in suggestions)
                          _StarterPill(
                            label: text,
                            onTap: () => onSuggestion(text),
                          ),
                      ],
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

/// An outlined starter pill under the greeting.
class _StarterPill extends StatelessWidget {
  const _StarterPill({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Material(
      color: s.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.tile),
        side: BorderSide(color: s.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              HeroIcon(HeroIcons.sparkles, size: 16, color: s.onSurfaceVariant),
              const SizedBox(width: Space.s),
              Flexible(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: t.labelLarge?.copyWith(
                    color: s.onSurface.withValues(alpha: 0.85),
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Server is waking up", "offline" or "paused by the admin".
class _Banner extends StatelessWidget {
  const _Banner({
    required this.text,
    required this.icon,
    required this.accent,
    this.busy = false,
    this.onRetry,
  });
  final String text;
  final HeroIconData icon;
  final Color accent;
  final bool busy;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Layout.maxWidthPage),
          child: AppCard(
            borderColor: accent.withValues(alpha: 0.45),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
              child: Row(
                children: [
                  if (busy)
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: accent,
                      ),
                    )
                  else
                    HeroIcon(icon, size: 20, color: accent),
                  const SizedBox(width: 12),
                  Expanded(child: Text(text, style: t.bodyMedium)),
                  if (onRetry != null)
                    TextButton(
                      onPressed: onRetry,
                      child: Text(context.l10n.retryNow),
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

class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.onSettings});
  final String text;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Layout.maxWidthPage),
          child: AppCard(
            child: SettingRow(
              icon: HeroIcons.exclamationTriangle,
              accent: Accent.amber,
              title: text,
              onTap: onSettings,
            ),
          ),
        ),
      ),
    );
  }
}
