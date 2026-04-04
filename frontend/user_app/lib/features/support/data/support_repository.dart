import '../../../core/network/dio_client.dart';

class SupportRepository {
  SupportRepository();

  Future<void> createTicket({
    required int category,
    required int priority,
    required String title,
    required String description,
  }) async {
    await DioClient.instance.post(
      '/support/tickets',
      data: {
        'category': category,
        'priority': priority,
        'title': title,
        'description': description,
      },
    );
  }

  Future<List<Map<String, dynamic>>> getMyTickets() async {
    final response = await DioClient.instance.get('/support/tickets/my');
    final data = response.data;

    if (data is List) {
      return data
          .whereType<Map>()
          .map((e) => e.cast<String, dynamic>())
          .toList();
    }

    if (data is Map<String, dynamic>) {
      final nested = data['data'] ?? data['items'] ?? data['results'] ?? data['tickets'];
      if (nested is List) {
        return nested
            .whereType<Map>()
            .map((e) => e.cast<String, dynamic>())
            .toList();
      }
    }

    return const [];
  }
}
