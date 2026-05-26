import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import 'message_model.dart';

class HistoryPage {
  final List<ChatMessage> messages; // newest-first as returned by server
  final String? nextCursor;
  HistoryPage(this.messages, this.nextCursor);
}

class MessageRepository {
  MessageRepository(this._api);
  final ApiClient _api;

  Future<HistoryPage> getHistory(String peerId, {String? cursor, int limit = 20}) async {
    final q = <String, String>{'limit': '$limit'};
    if (cursor != null) q['cursor'] = cursor;
    final qs = q.entries.map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}').join('&');
    final res = await _api.get('${ApiEndpoints.history(peerId)}?$qs');
    final raw = (res['messages'] as List).cast<Map<String, dynamic>>();
    return HistoryPage(
      raw.map(ChatMessage.fromServer).toList(),
      res['nextCursor']?.toString(),
    );
  }

  Future<void> markRead(String peerId) => _api.post(ApiEndpoints.markRead(peerId));
}
