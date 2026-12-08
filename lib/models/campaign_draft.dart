import 'dart:io';

class CampaignDraft {
  CampaignDraft._();

  static final current = CampaignDraft._();

  String name = '';
  String category = '';
  String deadline = '';
  String locationType = '';
  String state = '';
  String city = '';
  int minimumFollowers = 0;
  int creatorCount = 0;
  int reels = 0;
  int stories = 0;
  int posts = 0;
  num budgetPerInfluencer = 0;
  String description = '';
  List<String> genders = [];
  String age = '';
  File? image;
  File? video;
  Object? id;
  String? imageUrl;
  String? videoUrl;

  num get totalBudget => budgetPerInfluencer * creatorCount;

  static const _monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static String _dateForForm(dynamic value) {
    final raw = value?.toString().trim() ?? '';
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(raw);
    if (match == null) return raw;
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    if (month < 1 || month > 12 || day < 1 || day > 31) return raw;
    final parsed = DateTime.tryParse(
      '${match.group(1)}-${match.group(2)}-${match.group(3)}',
    );
    if (parsed == null ||
        parsed.year != year ||
        parsed.month != month ||
        parsed.day != day) {
      return raw;
    }
    return '$day ${_monthNames[month - 1]} $year';
  }

  void loadFromCampaign(Map<String, dynamic> campaign) {
    clear();
    id = campaign['id'] ?? campaign['campaign_id'];
    imageUrl = campaign['campaign_image']?.toString();
    videoUrl = campaign['sample_video']?.toString();
    name = campaign['campaign_name']?.toString() ?? '';
    category = campaign['influencer_category']?.toString() ?? '';
    deadline = _dateForForm(campaign['deadline']);
    state = campaign['state']?.toString() ?? '';
    city = campaign['city']?.toString() ?? '';
    description = campaign['description']?.toString() ?? '';
    minimumFollowers = _asInt(campaign['minimum_followers']);
    creatorCount = _asInt(campaign['number_of_influencers']);
    reels = _asInt(campaign['reels']);
    stories = _asInt(campaign['stories']);
    posts = _asInt(campaign['posts']);
    budgetPerInfluencer = _asNum(campaign['budget_per_influencer']);
    age = campaign['age']?.toString() ?? '';
    final rawGenders = campaign['genders'] ?? campaign['gender'];
    if (rawGenders is List) {
      genders = rawGenders.map((value) => value.toString()).toList();
    } else if (rawGenders != null && rawGenders.toString().trim().isNotEmpty) {
      genders = rawGenders
          .toString()
          .split(',')
          .map((value) => value.trim())
          .toList();
    }
  }

  static int _asInt(dynamic value) =>
      int.tryParse(value?.toString() ?? '') ?? 0;

  static num _asNum(dynamic value) =>
      num.tryParse(value?.toString() ?? '') ?? 0;

  void clear() {
    name = category = deadline = locationType = state = city = description =
        age = '';
    minimumFollowers = creatorCount = reels = stories = posts = 0;
    budgetPerInfluencer = 0;
    genders = [];
    image = video = null;
    id = null;
    imageUrl = videoUrl = null;
  }
}
