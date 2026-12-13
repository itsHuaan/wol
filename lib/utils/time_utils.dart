import 'package:material_ui/material_ui.dart';

/// Formats [timestamp] as a concise, human-readable relative or local time label.
String formatFriendlyTimestamp(
  BuildContext context,
  DateTime timestamp, {
  DateTime? now,
}) {
  final current = now ?? DateTime.now();
  final diff = current.difference(timestamp);

  if (diff.inSeconds < 45) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24 && current.day == timestamp.day) {
    return MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(timestamp),
    );
  }
  return MaterialLocalizations.of(context).formatShortDate(timestamp);
}
