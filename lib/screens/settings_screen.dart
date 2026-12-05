import 'package:flutter/material.dart';

import '../data/store.dart';
import '../models/athlete.dart';
import '../theme.dart';
import 'onboarding.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _name;
  late final TextEditingController _goal;
  final _key = TextEditingController();
  late Experience _experience;
  late int _days;
  String? _goalError;

  /// Last four characters of the stored key, or null when there is none.
  String? _keyTail;
  bool _keyLoaded = false;

  @override
  void initState() {
    super.initState();
    final p = store.profile!;
    _name = TextEditingController(text: p.name);
    _goal = TextEditingController(text: p.discipline.format(p.goal, withUnit: false));
    _experience = p.experience;
    _days = p.daysPerWeek;
    _loadKey();
  }

  @override
  void dispose() {
    _name.dispose();
    _goal.dispose();
    _key.dispose();
    super.dispose();
  }

  Future<void> _loadKey() async {
    final key = await store.apiKey();
    if (!mounted) return;
    setState(() {
      _keyLoaded = true;
      _keyTail = key == null || key.isEmpty ? null : (key.length > 4 ? key.substring(key.length - 4) : key);
    });
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _saveProfile() async {
    final p = store.profile!;
    final d = p.discipline;
    final goal = d.parse(_goal.text);
    final problem = d.validate(goal);
    if (problem != null) {
      setState(() => _goalError = problem);
      return;
    }
    FocusScope.of(context).unfocus();
    await store.updateProfile(p.copyWith(
      name: _name.text.trim(),
      goal: goal,
      experience: _experience,
      daysPerWeek: _days,
    ));
    if (mounted) _toast('Saved. Your plan and estimate have been updated.');
  }

  Future<void> _saveKey() async {
    final key = _key.text.trim();
    if (key.isEmpty) return;
    FocusScope.of(context).unfocus();
    await store.setApiKey(key);
    _key.clear();
    await _loadKey();
    if (mounted) _toast('API key saved. The coach is ready in the Coach tab.');
  }

  Future<void> _removeKey() async {
    await store.setApiKey(null);
    await _loadKey();
    if (mounted) _toast('API key removed from this phone.');
  }

  Future<bool> _confirm({
    required String title,
    required String body,
    required String action,
    bool destructive = false,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action, style: TextStyle(color: destructive ? coral : null)),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _changeEvent() async {
    final p = store.profile!;
    final ok = await _confirm(
      title: 'Change sport or event?',
      body:
          'You\'ll set up a new goal. If you pick a different event, your ${p.discipline.name} results, form checks and coach chat are cleared, because they wouldn\'t be comparable.',
      action: 'Continue',
    );
    if (!ok || !mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SportSelectionScreen(name: p.name)),
    );
  }

  Future<void> _resetAll() async {
    final ok = await _confirm(
      title: 'Reset Sportiva?',
      body:
          'This permanently deletes your profile, results, form checks, coach chat and saved API key from this phone. It can\'t be undone.',
      action: 'Delete everything',
      destructive: true,
    );
    if (!ok || !mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      (route) => false,
    );
    await store.setApiKey(null);
    await store.resetAll();
  }

  @override
  Widget build(BuildContext context) {
    final p = store.profile;
    if (p == null) return const Scaffold();
    final d = p.discipline;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 5, 20, 35),
          children: [
            // ---------------------------------------------------- Profile
            const SectionLabel('Profile & goal'),
            const SizedBox(height: 12),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconBadge(p.sport.icon, color: p.sport.color),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(d.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 2),
                            Text(
                              '${p.sport.name} · started at ${d.format(p.baseline)}',
                              style: TextStyle(color: muted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 24,
                    decoration: const InputDecoration(
                      fillColor: cardColor2,
                      labelText: 'Name',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _goal,
                    keyboardType: d.clock
                        ? TextInputType.datetime
                        : const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) {
                      if (_goalError != null) setState(() => _goalError = null);
                    },
                    decoration: InputDecoration(
                      fillColor: cardColor2,
                      labelText: 'Goal · ${d.metricLabel.toLowerCase()}',
                      suffixText: d.inputHint,
                      errorText: _goalError,
                      errorMaxLines: 2,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text('Training experience', style: TextStyle(color: muted, fontSize: 12)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (final e in Experience.values)
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(right: e == Experience.values.last ? 0 : 8),
                            child: Material(
                              color: e == _experience ? purple : cardColor2,
                              borderRadius: BorderRadius.circular(14),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => setState(() => _experience = e),
                                child: SizedBox(
                                  height: 46,
                                  child: Center(
                                    child: Text(
                                      e.label,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: e == _experience
                                            ? Colors.white
                                            : Colors.white.withValues(alpha: .75),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text('Training days a week', style: TextStyle(color: muted, fontSize: 12)),
                  const SizedBox(height: 8),
                  DaysPicker(value: _days, onChanged: (v) => setState(() => _days = v)),
                  const SizedBox(height: 20),
                  PrimaryButton(label: 'Save changes', height: 50, onPressed: _saveProfile),
                ],
              ),
            ),
            const SizedBox(height: 26),

            // ---------------------------------------------------- AI coach
            const SectionLabel('AI coach'),
            const SizedBox(height: 12),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!_keyLoaded)
                    const SizedBox(height: 46)
                  else if (_keyTail != null) ...[
                    Row(
                      children: [
                        const IconBadge(Icons.check_circle, color: green),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Connected',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 2),
                              Text('Claude API key ending …$_keyTail',
                                  style: TextStyle(color: muted, fontSize: 12)),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: _removeKey,
                          child: const Text('Remove', style: TextStyle(color: coral)),
                        ),
                      ],
                    ),
                  ] else ...[
                    TextField(
                      controller: _key,
                      obscureText: true,
                      autocorrect: false,
                      enableSuggestions: false,
                      onSubmitted: (_) => _saveKey(),
                      decoration: const InputDecoration(
                        fillColor: cardColor2,
                        labelText: 'Claude API key',
                        hintText: 'sk-ant-…',
                      ),
                    ),
                    const SizedBox(height: 12),
                    PrimaryButton(label: 'Save key', icon: Icons.key, height: 50, onPressed: _saveKey),
                  ],
                  const SizedBox(height: 14),
                  Text(
                    'The coach chat runs on Claude, made by Anthropic. Create an API key in the Claude Console and paste it here. '
                    'It is kept in this phone\'s secure keystore and only ever sent to api.anthropic.com. '
                    'Chat usage is billed to your Anthropic account. Everything else in Sportiva works without a key.',
                    style: TextStyle(color: faint, fontSize: 12, height: 1.45),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 26),

            // ---------------------------------------------------- Data
            const SectionLabel('Your data'),
            const SizedBox(height: 12),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Column(
                children: [
                  _ActionRow(
                    icon: Icons.swap_horiz,
                    title: 'Change sport or event',
                    subtitle: 'Set up a new goal',
                    onTap: _changeEvent,
                  ),
                  Container(height: 1, color: hairline, margin: const EdgeInsets.symmetric(horizontal: 12)),
                  _ActionRow(
                    icon: Icons.delete_outline,
                    title: 'Reset everything',
                    subtitle: 'Delete all Sportiva data from this phone',
                    color: coral,
                    onTap: _resetAll,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'Sportiva 1.0 · Your profile, results and form checks are stored only on this phone. '
              'Sportiva gives training guidance, not medical advice — stop if something hurts and see a professional.',
              textAlign: TextAlign.center,
              style: TextStyle(color: faint, fontSize: 11, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _ActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.color = lightPurple,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        child: Row(
          children: [
            IconBadge(icon, color: color, size: 40),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(color: muted, fontSize: 12)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: faint),
          ],
        ),
      ),
    );
  }
}
