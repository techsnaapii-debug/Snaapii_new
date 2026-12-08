import 'package:flutter_test/flutter_test.dart';
import 'package:snaapii/services/automation_api.dart';

void main() {
  group('CommentAutomationDraft', () {
    test('serializes fields expected by the Flutter Swagger', () {
      const draft = CommentAutomationDraft(
        name: 'Comment to DM',
        postId: '17900000000000001',
        applyToAllPosts: false,
        triggerType: 'specific_keywords',
        keywords: ['price', 'link'],
        dmMessage: 'Here you go!',
        dmLink: 'https://example.com',
        dmLinkTitle: 'Shop now',
        openingMessageEnabled: true,
        openingMessageText: 'Tap below to continue',
        openingMessageButtonText: 'Send link',
        askToFollowEnabled: false,
        followPromptText: 'Please follow my account.',
        visitProfileButtonText: 'Visit Profile',
        imFollowingButtonText: "I'm following",
        replyPublicly: true,
        publicReplies: ['Sent you a DM'],
        instagramUsername: 'creator',
      );

      final json = draft.toJson();
      expect(json['name'], 'Comment to DM');
      expect(json['automation_name'], 'Comment to DM');
      expect(json['post_id'], '17900000000000001');
      expect(json['apply_to_all_posts'], isFalse);
      expect(json['trigger_type'], 'specific_keywords');
      expect(json['keywords'], ['price', 'link']);
      expect(json['dm_message'], 'Here you go!');
      expect(json['dm_link'], 'https://example.com');
      expect(json['dm_link_title'], 'Shop now');
      expect(json['opening_message_enabled'], isTrue);
      expect(json['opening_message_text'], 'Tap below to continue');
      expect(json['opening_message_button_text'], 'Send link');
      expect(json['ask_to_follow_enabled'], isFalse);
      expect(json['follow_prompt_text'], 'Please follow my account.');
      expect(json.containsKey('follow_prompt_2_text'), isFalse);
      expect(json['reply_publicly'], isTrue);
      expect(json['public_replies'], ['Sent you a DM']);
      expect(json['instagram_username'], 'creator');
      expect(json['is_active'], isTrue);
      expect(json.containsKey('visit_profile_button_text'), isFalse);
      expect(json.containsKey('im_following_button_text'), isFalse);
    });

    test('omits post id when applying to all posts', () {
      const draft = CommentAutomationDraft(
        name: 'All posts',
        postId: 'unused-id',
        applyToAllPosts: true,
        triggerType: 'any_comment',
        keywords: [],
        dmMessage: 'Thanks!',
        dmLink: '',
        dmLinkTitle: '',
        openingMessageEnabled: false,
        openingMessageText: '',
        openingMessageButtonText: '',
        askToFollowEnabled: false,
        followPromptText: '',
        visitProfileButtonText: 'Visit Profile',
        imFollowingButtonText: "I'm following",
        replyPublicly: false,
        publicReplies: [],
        instagramUsername: '',
      );

      final json = draft.toJson();
      expect(json['apply_to_all_posts'], isTrue);
      expect(json.containsKey('post_id'), isFalse);
      expect(json['trigger_type'], 'any_comment');
    });
  });
}
