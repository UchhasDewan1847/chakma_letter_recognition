import 'package:flutter/material.dart';

import '../models/letter_category.dart';
import '../services/progress_store.dart';
import '../widgets/app_background.dart';
import 'free_draw_screen.dart';
import 'practice_screen.dart';

/// The character grid for one practice category (consonants or numbers).
///
/// Stateful because each tile shows a bronze/silver/gold badge once its
/// character reaches that tier (see [ProgressStore.badgeForMatches]); match
/// counts are loaded on open and again after every practice session, so a
/// fresh badge appears the moment you come back.
class LetterSelectScreen extends StatefulWidget {
  const LetterSelectScreen({super.key, required this.category});

  final LetterCategory category;

  @override
  State<LetterSelectScreen> createState() => _LetterSelectScreenState();
}

class _LetterSelectScreenState extends State<LetterSelectScreen> {
  Map<String, int> _matchCounts = const {};
  // Everything starts unlocked until the first load returns, so the grid
  // doesn't flash locked before progress is known.
  Set<String>? _unlockedGlyphs;

  @override
  void initState() {
    super.initState();
    _loadProgress();
  }

  Future<void> _loadProgress() async {
    final counts = await ProgressStore.matchCounts(widget.category.letters);
    final unlocked = await ProgressStore.unlockedGlyphs(widget.category.letters);
    if (!mounted) return;
    setState(() {
      _matchCounts = counts;
      _unlockedGlyphs = unlocked;
    });
  }

  ({IconData icon, Color color})? _badgeVisual(MasteryBadge badge) {
    switch (badge) {
      case MasteryBadge.gold:
        return (icon: Icons.emoji_events, color: Colors.amber.shade600);
      case MasteryBadge.silver:
        return (icon: Icons.emoji_events, color: Colors.blueGrey.shade300);
      case MasteryBadge.bronze:
        return (icon: Icons.emoji_events, color: Colors.brown.shade400);
      case MasteryBadge.none:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final letters = widget.category.letters;

    return AppBackground(
      child: Scaffold(
        // Transparent so the blurred illustration shows through.
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text('Choose a ${widget.category.itemNoun}'),
          centerTitle: true,
        ),
        // floatingActionButton lives on the Scaffold (not in the body) so it
        // floats above the grid and stays put while the grid scrolls.
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => FreeDrawScreen(category: widget.category),
              ),
            );
          },
          icon: const Icon(Icons.gesture),
          label: const Text('Free draw'),
        ),
        body: GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
          ),
          itemCount: letters.length,
          itemBuilder: (context, index) {
            final letter = letters[index];
            final badge = _badgeVisual(
                ProgressStore.badgeForMatches(_matchCounts[letter.glyph] ?? 0));
            // Null means progress hasn't loaded yet — treat as unlocked so
            // the grid doesn't flash locked tiles before the first read.
            final isLocked =
                _unlockedGlyphs != null && !_unlockedGlyphs!.contains(letter.glyph);

            return Opacity(
              opacity: isLocked ? 0.45 : 1,
              child: Card(
                elevation: 0,
                color: theme.colorScheme.surfaceVariant,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () async {
                    if (isLocked) {
                      final previous = letters[index - 1];
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(
                          'Get ${ProgressStore.dailyGoalMinMatches} of '
                          '${ProgressStore.dailyGoalAttempts} tries right on '
                          '"${previous.name}" today to unlock this ${widget.category.itemNoun}.',
                        ),
                      ));
                      return;
                    }
                    // Wait for the practice screen to close, then re-read
                    // progress — the session may have just earned a badge
                    // or unlocked the next letter.
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PracticeScreen(
                          letter: letter,
                          category: widget.category,
                        ),
                      ),
                    );
                    _loadProgress();
                  },
                  child: Stack(
                    children: [
                      if (isLocked)
                        Positioned(
                          top: 6,
                          right: 8,
                          child: Icon(
                            Icons.lock_outline,
                            size: 18,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        )
                      else if (badge != null)
                        Positioned(
                          top: 6,
                          right: 8,
                          child: Icon(badge.icon, size: 20, color: badge.color),
                        ),
                      Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              letter.glyph,
                              style: theme.textTheme.displaySmall?.copyWith(
                                color: theme.colorScheme.primary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              letter.name,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
