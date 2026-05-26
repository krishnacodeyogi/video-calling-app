import 'package:intl/intl.dart';

String chatTimestamp(DateTime dt) {
  final now = DateTime.now();
  final local = dt.toLocal();
  if (now.year == local.year && now.month == local.month && now.day == local.day) {
    return DateFormat('HH:mm').format(local);
  }
  if (now.difference(local).inDays < 7) return DateFormat('EEE HH:mm').format(local);
  return DateFormat('dd MMM HH:mm').format(local);
}

String lastSeenLabel(DateTime? lastSeen, {required bool isOnline}) {
  if (isOnline) return 'Online';
  if (lastSeen == null) return 'Offline';
  final diff = DateTime.now().difference(lastSeen.toLocal());
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  return DateFormat('dd MMM').format(lastSeen.toLocal());
}
