import 'package:flutter/material.dart';

/// A compact GitHub-contributions-style grid: one column per week, one
/// cell per day, shaded by how many practice checks happened that day.
/// Scrolls horizontally and opens already scrolled to the most recent week.
class ActivityHeatmap extends StatefulWidget {
  const ActivityHeatmap({super.key, required this.activity});

  /// Oldest-first, one entry per day (see `ActivityStore.recentActivity`).
  final Map<DateTime, int> activity;

  @override
  State<ActivityHeatmap> createState() => _ActivityHeatmapState();
}

class _ActivityHeatmapState extends State<ActivityHeatmap> {
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Color _colorFor(BuildContext context, int? count) {
    final theme = Theme.of(context);
    if (count == null) return Colors.transparent;
    if (count == 0) return theme.colorScheme.surfaceVariant;
    if (count <= 2) return theme.colorScheme.primary.withOpacity(0.35);
    if (count <= 5) return theme.colorScheme.primary.withOpacity(0.65);
    return theme.colorScheme.primary;
  }

  @override
  Widget build(BuildContext context) {
    final days = widget.activity.entries.toList();
    if (days.isEmpty) return const SizedBox.shrink();

    // Pad the front so the first column starts on a Sunday, like GitHub's
    // graph, then chunk into 7-day (Sun-Sat) columns.
    final firstWeekday = days.first.key.weekday % 7; // DateTime.sunday -> 0
    final padded = <MapEntry<DateTime, int>?>[
      for (var i = 0; i < firstWeekday; i++) null,
      ...days,
    ];
    final weeks = <List<MapEntry<DateTime, int>?>>[
      for (var i = 0; i < padded.length; i += 7)
        padded.sublist(i, i + 7 > padded.length ? padded.length : i + 7),
    ];

    return SingleChildScrollView(
      controller: _scrollController,
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final week in weeks)
            Padding(
              padding: const EdgeInsets.only(right: 3),
              child: Column(
                children: [
                  for (final day in week)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Tooltip(
                        message: day == null
                            ? ''
                            : '${day.key.year}-${day.key.month}-${day.key.day}: '
                                '${day.value} ${day.value == 1 ? 'check' : 'checks'}',
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: _colorFor(context, day?.value),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
