import 'dart:convert';

class DealMessagePreview {
  const DealMessagePreview._(this.text, this.sentAt);

  final String text;
  final DateTime? sentAt;

  factory DealMessagePreview.fromDeal(Map<String, dynamic> deal) {
    final raw = _decode(
      deal['last_message'] ??
          deal['latest_message'] ??
          deal['last_message_content'] ??
          deal['latest_message_content'],
    );
    final message = raw is Map ? raw : null;
    final content = _decode(message?['content'] ?? raw);
    final details = content is Map ? content : null;
    final type = _text(
      message?['message_type'] ??
          message?['type'] ??
          deal['last_message_type'] ??
          deal['latest_message_type'] ??
          details?['message_type'] ??
          details?['type'],
    ).toLowerCase();
    final mime = _text(
      details?['mime_type'] ??
          message?['mime_type'] ??
          deal['last_message_mime_type'],
    ).toLowerCase();
    final date = DateTime.tryParse(
      _text(
        deal['last_message_at'] ??
            deal['last_message_time'] ??
            deal['latest_message_at'] ??
            message?['created_at'],
      ),
    );
    final body = _text(
      details?['text'] ??
          details?['caption'] ??
          details?['message'] ??
          message?['caption'],
    );
    final amount = details?['amount'] ?? details?['offer_amount'];
    final mediaLabel = switch ((type, mime.split('/').first)) {
      ('image' || 'photo', _) || (_, 'image') => 'Photo',
      ('video', _) || (_, 'video') => 'Video',
      ('audio', _) || (_, 'audio') => 'Audio',
      ('attachment' || 'media' || 'file', _) => 'File',
      _ => '',
    };
    final summary = switch (content) {
      _ when mediaLabel.isNotEmpty => body.isEmpty ? mediaLabel : body,
      _ when amount != null && (type == 'offer' || type.isEmpty) =>
        'Offer: ₹$amount',
      _ when body.isNotEmpty => body,
      _ when details?['links'] is List || type == 'link' => 'Link',
      String value => value.trim(),
      _ when type == 'offer' => 'Offer sent',
      _ => '',
    };
    return DealMessagePreview._(summary, date);
  }

  static String _text(Object? value) => value is String ? value.trim() : '';

  static Object? _decode(Object? value) {
    if (value is! String) return value;
    final text = value.trim();
    if (!text.startsWith('{') && !text.startsWith('[')) return text;
    try {
      return jsonDecode(text);
    } on FormatException {
      return text;
    }
  }
}
