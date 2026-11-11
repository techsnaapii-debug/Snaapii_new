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

  num get totalBudget => budgetPerInfluencer * creatorCount;

  void clear() {
    name = category = deadline = locationType = state = city = description =
        age = '';
    minimumFollowers = creatorCount = reels = stories = posts = 0;
    budgetPerInfluencer = 0;
    genders = [];
    image = video = null;
  }
}
