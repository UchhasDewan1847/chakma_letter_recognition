import 'package:flutter/material.dart';

import '../models/letter_category.dart';
import '../services/activity_store.dart';
import '../services/audio_service.dart';
import '../services/certificate_service.dart';
import '../services/progress_store.dart';
import '../services/reminder_service.dart';
import '../services/user_name_store.dart';
import '../widgets/activity_heatmap.dart';
import '../widgets/app_background.dart';
import 'certificate_screen.dart';

/// Name entry, the daily reminder toggle, practice-activity heatmap, and
/// the mastery certificate.
///
/// Reachable from the medal icon on [HomeScreen]. The name is typed once
/// during onboarding but can be set or changed here too — it only exists
/// so a real name can go on the certificate PDF once every category is
/// fully mastered.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _nameController = TextEditingController();
  String? _savedName;
  bool _certificateEarned = false;
  Map<String, int> _masteredCounts = const {};
  Map<DateTime, int> _recentActivity = const {};
  bool _reminderEnabled = false;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 19, minute: 0);
  bool _audioMuted = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final name = await UserNameStore.name();
    final earned = await CertificateService.isEarned();
    final counts = <String, int>{
      for (final category in practiceCategories)
        category.title:
            (await ProgressStore.masteredGlyphs(category.letters)).length,
    };
    final activity = await ActivityStore.recentActivity();
    final reminderEnabled = await ReminderService.isEnabled();
    final reminderTime = await ReminderService.time();
    if (!mounted) return;
    setState(() {
      _savedName = name;
      _nameController.text = name ?? '';
      _certificateEarned = earned;
      _masteredCounts = counts;
      _recentActivity = activity;
      _reminderEnabled = reminderEnabled;
      _reminderTime = reminderTime;
      _audioMuted = AudioService.isMuted;
      _loaded = true;
    });
  }

  Future<void> _toggleAudio(bool muted) async {
    await AudioService.setMuted(muted);
    if (mounted) setState(() => _audioMuted = muted);
  }

  Future<void> _saveName() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please type a name first.')),
      );
      return;
    }
    await UserNameStore.setName(name);
    if (!mounted) return;
    setState(() => _savedName = name);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Saved!')),
    );
  }

  Future<void> _toggleReminder(bool value) async {
    if (!value) {
      await ReminderService.disable();
      if (mounted) setState(() => _reminderEnabled = false);
      return;
    }

    final picked = await showTimePicker(
      context: context,
      initialTime: _reminderTime,
      helpText: 'Remind me at',
    );
    if (picked == null) return; // Cancelled the time picker.

    final enabled = await ReminderService.enable(picked);
    if (!mounted) return;
    if (!enabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Notification permission was denied.'),
        ),
      );
      return;
    }
    setState(() {
      _reminderEnabled = true;
      _reminderTime = picked;
    });
  }

  int get _totalLetters =>
      practiceCategories.fold(0, (sum, c) => sum + c.letters.length);
  int get _totalMastered =>
      _masteredCounts.values.fold(0, (sum, count) => sum + count);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Profile & certificate'),
          centerTitle: true,
        ),
        body: !_loaded
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    Card(
                      elevation: 0,
                      color: theme.colorScheme.surfaceVariant,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20)),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text('Your name', style: theme.textTheme.titleMedium),
                            const SizedBox(height: 4),
                            Text(
                              'Used on your certificate once you master the '
                              'whole alphabet.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _nameController,
                              decoration: const InputDecoration(
                                hintText: 'Type your name',
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: _saveName,
                              child: const Text('Save name'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      elevation: 0,
                      color: theme.colorScheme.surfaceVariant,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20)),
                      child: SwitchListTile(
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 20),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20)),
                        title: const Text('Daily reminder'),
                        subtitle: Text(
                          _reminderEnabled
                              ? 'Reminds you at ${_reminderTime.format(context)}'
                              : 'Off — get a nudge to finish today\'s goal.',
                        ),
                        value: _reminderEnabled,
                        onChanged: _toggleReminder,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      elevation: 0,
                      color: theme.colorScheme.surfaceVariant,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20)),
                      child: SwitchListTile(
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 20),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20)),
                        title: const Text('Background music & sounds'),
                        subtitle: Text(
                          _audioMuted
                              ? 'Muted'
                              : 'Plays softly while you browse and practice.',
                        ),
                        value: !_audioMuted,
                        onChanged: (enabled) => _toggleAudio(!enabled),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text('Your progress',
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 12),
                    for (final category in practiceCategories)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          '${category.title}: '
                          '${_masteredCounts[category.title] ?? 0} of '
                          '${category.letters.length} mastered',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    const SizedBox(height: 16),
                    Text('Practice activity',
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 12),
                    ActivityHeatmap(activity: _recentActivity),
                    const SizedBox(height: 24),
                    Card(
                      elevation: 0,
                      color: theme.colorScheme.primaryContainer,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20)),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: _certificateEarned
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    '🎉 You\'ve mastered the whole Chakma '
                                    'alphabet!',
                                    style: theme.textTheme.titleMedium?.copyWith(
                                        color: theme
                                            .colorScheme.onPrimaryContainer),
                                  ),
                                  const SizedBox(height: 16),
                                  FilledButton.icon(
                                    onPressed: _savedName == null
                                        ? null
                                        : () => Navigator.of(context).push(
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    CertificateScreen(
                                                        name: _savedName!),
                                              ),
                                            ),
                                    icon: const Icon(Icons.workspace_premium),
                                    label: const Text('View / export certificate'),
                                  ),
                                  if (_savedName == null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Text(
                                        'Type your name above first so it can '
                                        'go on it.',
                                        style: theme.textTheme.bodySmall?.copyWith(
                                            color: theme.colorScheme
                                                .onPrimaryContainer),
                                      ),
                                    ),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    'Master every letter, number, and vowel '
                                    'to earn your certificate.',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                        color: theme
                                            .colorScheme.onPrimaryContainer),
                                  ),
                                  const SizedBox(height: 12),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: _totalLetters == 0
                                          ? 0
                                          : _totalMastered / _totalLetters,
                                      minHeight: 6,
                                    ),
                                  ),
                                ],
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
