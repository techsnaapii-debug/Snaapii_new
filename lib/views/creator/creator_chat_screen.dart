import 'package:flutter/material.dart';

import '../brand/chat/chat_screen_3.dart';

class CreatorChatScreen extends StatelessWidget {
  const CreatorChatScreen({super.key}) : _showCampaigns = false;

  const CreatorChatScreen.campaignManagement({super.key})
    : _showCampaigns = true;

  final bool _showCampaigns;

  @override
  Widget build(BuildContext context) =>
      ChatScreen3(isCreator: true, showCreatorCampaigns: _showCampaigns);
}
