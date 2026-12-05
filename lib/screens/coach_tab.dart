import 'package:flutter/material.dart';

import '../data/store.dart';
import '../logic/claude_client.dart';
import '../logic/coach.dart';
import '../models/athlete.dart';
import '../nav.dart';
import '../theme.dart';
import 'settings_screen.dart';

class CoachTab extends StatefulWidget {
  const CoachTab({super.key});

  @override
  State<CoachTab> createState() => _CoachTabState();
}

class _CoachTabState extends State<CoachTab> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _focus = FocusNode();

  bool _hasKey = false;
  bool _sending = false;
  bool _stopRequested = false;
  String _streaming = '';
  String? _notice;
  bool _noticeIsKeyProblem = false;

  @override
  void initState() {
    super.initState();
    store.addListener(_onStoreChanged);
    coachDraft.addListener(_takeDraft);
    _checkKey();
    _takeDraft();
  }

  @override
  void dispose() {
    store.removeListener(_onStoreChanged);
    coachDraft.removeListener(_takeDraft);
    _input.dispose();
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onStoreChanged() {
    _checkKey();
    if (mounted) setState(() {});
  }

  Future<void> _checkKey() async {
    final key = await store.apiKey();
    if (!mounted) return;
    final has = key != null && key.isNotEmpty;
    if (has != _hasKey) {
      setState(() {
        _hasKey = has;
        if (has) {
          _notice = null;
          _noticeIsKeyProblem = false;
        }
      });
    }
  }

  /// Picks up a question handed over from another screen.
  void _takeDraft() {
    final draft = coachDraft.value;
    if (draft == null) return;
    coachDraft.value = null;
    _input.text = draft;
    _input.selection = TextSelection.collapsed(offset: draft.length);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send(String raw) async {
    final text = raw.trim();
    if (text.isEmpty || _sending || !store.hasProfile) return;
    final key = await store.apiKey();
    if (key == null || key.isEmpty) {
      if (mounted) setState(() => _hasKey = false);
      return;
    }

    final history = [...store.chat, ChatMessage('user', text)];
    _input.clear();
    setState(() {
      _sending = true;
      _stopRequested = false;
      _streaming = '';
      _notice = null;
      _noticeIsKeyProblem = false;
    });
    await store.setChat(history);
    _scrollToEnd();

    final reply = StringBuffer();
    String? notice;
    var keyProblem = false;
    try {
      final stream = streamCoachReply(
        apiKey: key,
        system: coachSystemPrompt(store),
        history: history,
      );
      await for (final chunk in stream) {
        if (!mounted) return;
        if (_stopRequested) break;
        reply.write(chunk);
        setState(() => _streaming = reply.toString());
        _scrollToEnd();
      }
      final finished = reply.toString().trim();
      if (finished.isEmpty) {
        if (!_stopRequested) notice = 'The coach didn\'t send a reply. Try again.';
      } else {
        await store.setChat([...history, ChatMessage('assistant', finished)]);
      }
    } on CoachRefusal {
      // A declined reply may have streamed some text first; none of it is kept.
      notice = 'The coach couldn\'t answer that one. Try asking it a different way.';
    } on CoachApiException catch (e) {
      notice = e.message;
      keyProblem = e.badKey;
    } catch (_) {
      notice = 'Something went wrong reaching the coach. Check your connection and try again.';
    }

    if (!mounted) return;
    setState(() {
      _sending = false;
      _streaming = '';
      _notice = notice;
      _noticeIsKeyProblem = keyProblem;
    });
    _scrollToEnd();
  }

  Future<void> _clearChat() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear this conversation?'),
        content: const Text('Your results, form checks and plan are not affected.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Clear')),
        ],
      ),
    );
    if (ok == true) {
      await store.setChat([]);
      if (mounted) setState(() => _notice = null);
    }
  }

  void _openSettings() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
  }

  @override
  Widget build(BuildContext context) {
    if (!store.hasProfile) return const SizedBox.shrink();
    final messages = store.chat;
    final insights = coachBriefing(store);

    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(20, 5, 20, 20),
            children: [
              Text('Built from your results, form and plan', style: TextStyle(color: muted, fontSize: 14)),
              const SizedBox(height: 7),
              const Text('Your coach', style: TextStyle(fontSize: 29, fontWeight: FontWeight.bold)),
              const SizedBox(height: 22),
              const SectionLabel("Today's briefing"),
              const SizedBox(height: 12),
              for (final insight in insights) ...[
                _InsightCard(insight),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 12),
              SectionLabel(
                'Ask your coach',
                trailing: messages.isEmpty || _sending
                    ? null
                    : InkWell(
                        onTap: _clearChat,
                        child: Text('Clear chat', style: TextStyle(color: faint, fontSize: 12)),
                      ),
              ),
              const SizedBox(height: 12),
              if (!_hasKey)
                _ConnectCard(onConnect: _openSettings)
              else if (messages.isEmpty && !_sending) ...[
                Text(
                  'Ask anything about your training. The coach already knows your numbers.',
                  style: TextStyle(color: muted, fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 12),
                for (final q in suggestedQuestions(store))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppCard(
                      radius: 16,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                      onTap: () => _send(q),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(q, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                          ),
                          const Icon(Icons.arrow_upward, size: 16, color: lightPurple),
                        ],
                      ),
                    ),
                  ),
              ],
              for (final m in messages) _Bubble(text: m.text, isUser: m.isUser),
              if (_sending) _Bubble(text: _streaming, isUser: false, pending: true),
              if (_notice != null)
                _Notice(
                  text: _notice!,
                  actionLabel: _noticeIsKeyProblem ? 'Open Settings' : null,
                  onAction: _noticeIsKeyProblem ? _openSettings : null,
                ),
            ],
          ),
        ),
        if (_hasKey) _inputBar(),
      ],
    );
  }

  Widget _inputBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 10, 10),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(top: BorderSide(color: hairline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: _input,
              focusNode: _focus,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Ask about training, technique, recovery…',
                contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: _sending ? cardColor2 : purple,
            shape: const CircleBorder(),
            child: IconButton(
              tooltip: _sending ? 'Stop' : 'Send',
              onPressed: _sending ? () => setState(() => _stopRequested = true) : () => _send(_input.text),
              icon: Icon(_sending ? Icons.stop : Icons.arrow_upward, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

class _InsightCard extends StatelessWidget {
  final Insight insight;

  const _InsightCard(this.insight);

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(insight.icon, color: insight.color),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(insight.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                const SizedBox(height: 5),
                Text(insight.body, style: TextStyle(color: muted, fontSize: 13, height: 1.45)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConnectCard extends StatelessWidget {
  final VoidCallback onConnect;

  const _ConnectCard({required this.onConnect});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: cardColor2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              IconBadge(Icons.auto_awesome),
              SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Switch on AI coaching',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Chat with a coach that knows your results, your form checks and today\'s session. '
            'It runs on Claude and needs a Claude API key, which you add once in Settings.',
            style: TextStyle(color: muted, fontSize: 13, height: 1.45),
          ),
          const SizedBox(height: 16),
          PrimaryButton(label: 'Add API key', icon: Icons.key, height: 50, onPressed: onConnect),
          const SizedBox(height: 10),
          Text(
            'The briefing above works without it.',
            style: TextStyle(color: faint, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final String text;
  final bool isUser;

  /// The reply is still being written.
  final bool pending;

  const _Bubble({required this.text, required this.isUser, this.pending = false});

  @override
  Widget build(BuildContext context) {
    final maxWidth = MediaQuery.of(context).size.width * .82;
    final Widget content;
    if (pending && text.isEmpty) {
      content = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2, color: lightPurple),
          ),
          const SizedBox(width: 10),
          Text('Thinking…', style: TextStyle(color: muted, fontSize: 14)),
        ],
      );
    } else {
      content = Text(text, style: const TextStyle(fontSize: 14.5, height: 1.45));
    }

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: maxWidth),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
        decoration: BoxDecoration(
          color: isUser ? purple : cardColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isUser ? 18 : 5),
            bottomRight: Radius.circular(isUser ? 5 : 18),
          ),
        ),
        child: content,
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _Notice({required this.text, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 2, bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: amber.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: amber.withValues(alpha: .4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: amber, size: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: const TextStyle(fontSize: 13, height: 1.4)),
                if (actionLabel != null) ...[
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: onAction,
                    child: Text(
                      actionLabel!,
                      style: const TextStyle(color: lightPurple, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
