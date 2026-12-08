import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:snaapii/widgets/app_back_icon.dart';
import '../../services/home_api.dart';
import '../../services/automation_api.dart';
import '../../services/auth_api.dart';
import 'creator_home_screen.dart';

class GoLiveScreen extends StatefulWidget {
  final File? selectedImage;
  final Map<String, dynamic>? selectedMedia;
  final Map<String, dynamic>? instagramProfile;
  final String automationTitle;
  final CommentAutomationDraft? commentDraft;

  const GoLiveScreen({
    super.key,
    this.selectedImage,
    this.selectedMedia,
    this.instagramProfile,
    this.automationTitle = 'Comment Automation',
    this.commentDraft,
  });

  @override
  State<GoLiveScreen> createState() => _GoLiveScreenState();
}

class _GoLiveScreenState extends State<GoLiveScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _isCreating = false;

  Future<void> _createAndGoLive() async {
    final draft = widget.commentDraft;
    if (draft == null || _isCreating) return;
    setState(() => _isCreating = true);
    try {
      await AutomationApi.createComment(draft);
    } on ApiException catch (error) {
      if (!mounted) return;
      Get.snackbar(
        'Could not create automation',
        error.message,
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 4),
      );
      return;
    } catch (error, stackTrace) {
      debugPrint('Comment automation request failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      Get.snackbar(
        'Could not create automation',
        error.toString(),
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 5),
      );
      return;
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }

    if (!mounted) return;
    Get.offAll(() => const CreatorHomeScreen());
    Get.snackbar(
      'Automation created',
      'Your comment automation is live on Instagram.',
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  String? get _selectedMediaUrl {
    final media = widget.selectedMedia;
    if (media == null) return null;
    for (final key in const [
      'thumbnail_url',
      'thumbnail',
      'media_url',
      'url',
    ]) {
      final value = media[key]?.toString();
      if (value != null && value.isNotEmpty) return value;
    }
    return null;
  }

  String get _username {
    final profile = widget.instagramProfile;
    final value = profile?['username']?.toString();
    return value == null || value.isEmpty ? 'Instagram account' : value;
  }

  String? get _profileImageUrl {
    final profile = widget.instagramProfile;
    final value = profile?['profile_picture_url']?.toString();
    return value == null || value.isEmpty ? null : value;
  }

  Widget _selectedMediaImage({
    required BoxFit fit,
    double? height,
    double? width,
  }) {
    final url = _selectedMediaUrl;
    if (url == null) {
      return Container(
        height: height,
        width: width,
        color: const Color(0xFFF3F4F6),
        alignment: Alignment.center,
        child: const Icon(Icons.image_outlined, color: Color(0xFF9CA3AF)),
      );
    }
    return Image.network(
      url,
      height: height,
      width: width,
      fit: fit,
      errorBuilder: (context, error, stackTrace) => Container(
        height: height,
        width: width,
        color: const Color(0xFFF3F4F6),
        alignment: Alignment.center,
        child: const Icon(
          Icons.broken_image_outlined,
          color: Color(0xFF9CA3AF),
        ),
      ),
    );
  }

  Widget _profileAvatar(double radius) {
    final imageUrl = _profileImageUrl;
    if (imageUrl == null) return const SizedBox.shrink();
    return CircleAvatar(
      radius: radius,
      backgroundImage: NetworkImage(
        imageUrl,
        headers: HomeApi.instagramImageHeaders,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                children: [
                  const SizedBox(height: 8),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        GestureDetector(
                          onTap: () => Get.back(),
                          behavior: HitTestBehavior.opaque,
                          child: const AppBackIcon(),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          widget.automationTitle,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF6B4EFF),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  Text(
                    '${widget.automationTitle} Preview',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF757575),
                    ),
                  ),
                  const SizedBox(height: 16),

                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 36.0),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(36),
                          border: Border.all(
                            color: const Color(0xFFC4B5FD),
                            width: 2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(
                                0xFF6B4EFF,
                              ).withValues(alpha: 0.08),
                              blurRadius: 16,
                              spreadRadius: 2,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(34),
                          child: PageView(
                            controller: _pageController,
                            onPageChanged: (index) {
                              setState(() {
                                _currentPage = index;
                              });
                            },
                            children: [
                              _buildSlide1(),
                              _buildSlide2(),
                              _buildSlide3(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(3, (index) {
                      final isActive = _currentPage == index;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        height: 7,
                        width: isActive ? 12 : 7,
                        decoration: BoxDecoration(
                          color: isActive
                              ? const Color(0xFF6B4EFF)
                              : const Color(0xFFE9D5FF),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 16),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(28, 0, 28, 20),
                    child: GestureDetector(
                      onTap: _isCreating ? null : _createAndGoLive,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        width: double.infinity,
                        height: 50,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(25),
                          gradient: const LinearGradient(
                            colors: [Color(0xFF8B5CF6), Color(0xFF6366F1)],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(
                                0xFF6B4EFF,
                              ).withValues(alpha: 0.3),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Center(
                          child: _isCreating
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Go Live',
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSlide1() {
    return Stack(
      children: [
        Positioned.fill(child: _selectedMediaImage(fit: BoxFit.cover)),

        Positioned(
          top: 10,
          left: 16,
          right: 16,
          child: _buildPhoneStatusBar(isDarkText: false),
        ),

        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 130,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.black.withValues(alpha: 0.75),
                  Colors.transparent,
                ],
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
              ),
            ),
          ),
        ),

        Positioned(
          right: 10,
          bottom: 22,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.favorite_border, color: Colors.white, size: 22),
              const SizedBox(height: 2),
              const Text(
                '6,323',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 9.5,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                  shadows: [Shadow(color: Colors.black45, blurRadius: 4)],
                ),
              ),
              const SizedBox(height: 12),

              const Icon(
                Icons.chat_bubble_outline,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(height: 2),
              const Text(
                '10',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 9.5,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                  shadows: [Shadow(color: Colors.black45, blurRadius: 4)],
                ),
              ),
              const SizedBox(height: 12),

              Transform.rotate(
                angle: -0.2,
                child: const Icon(
                  Icons.send_outlined,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                '78',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 9.5,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                  shadows: [Shadow(color: Colors.black45, blurRadius: 4)],
                ),
              ),
            ],
          ),
        ),

        Positioned(
          left: 12,
          right: 55,
          bottom: 16,
          child: Row(
            children: [
              _profileAvatar(13),
              const SizedBox(width: 8),
              Text(
                _username,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                  shadows: [Shadow(color: Colors.black45, blurRadius: 4)],
                ),
              ),
              const SizedBox(width: 18),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.white, width: 1.0),
                ),
                child: const Text(
                  'Follow',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSlide2() {
    return Column(
      children: [
        Expanded(
          flex: 9,
          child: Stack(
            children: [
              Positioned.fill(child: _selectedMediaImage(fit: BoxFit.cover)),
              Positioned(
                top: 10,
                left: 16,
                right: 16,
                child: _buildPhoneStatusBar(isDarkText: false),
              ),
            ],
          ),
        ),

        Expanded(
          flex: 11,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        image: DecorationImage(
                          image: AssetImage('assets/images/user_avatar.png'),
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                _username,
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black87,
                                ),
                              ),
                              SizedBox(width: 6),
                              Text(
                                '1m',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 10,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            widget.commentDraft?.dmLinkTitle.isNotEmpty == true
                                ? widget.commentDraft!.dmLinkTitle
                                : 'Instagram post',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 11,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.favorite_border,
                      size: 16,
                      color: Colors.grey,
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                Padding(
                  padding: const EdgeInsets.only(left: 18.0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          image: DecorationImage(
                            image: AssetImage('assets/images/user_avatar.png'),
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  _username,
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.black87,
                                  ),
                                ),
                                SizedBox(width: 6),
                                Text(
                                  '1m',
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 10,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                            RichText(
                              text: TextSpan(
                                children: [
                                  TextSpan(
                                    text: '@$_username ',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF6B4EFF),
                                    ),
                                  ),
                                  TextSpan(
                                    text:
                                        widget
                                                .commentDraft
                                                ?.publicReplies
                                                .isNotEmpty ==
                                            true
                                        ? widget
                                              .commentDraft!
                                              .publicReplies
                                              .first
                                        : 'Thanks for your comment.',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 11,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.favorite_border,
                        size: 16,
                        color: Colors.grey,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSlide3() {
    final draft = widget.commentDraft;
    final conversation = <Widget>[
      if (draft?.openingMessageEnabled == true) ...[
        _buildIncomingBubble(
          text: draft!.openingMessageText,
          actionButtons: [
            _buildPillActionButton(draft.openingMessageButtonText),
          ],
        ),
        const SizedBox(height: 8),
        _buildOutgoingBubble(draft.openingMessageButtonText),
        const SizedBox(height: 8),
      ],
      if (draft?.askToFollowEnabled == true) ...[
        _buildIncomingBubble(
          text: draft!.followPromptText,
          actionButtons: [
            _buildPillActionButton(draft.visitProfileButtonText),
            const SizedBox(height: 4),
            _buildPillActionButton(draft.imFollowingButtonText),
          ],
        ),
        const SizedBox(height: 8),
        _buildOutgoingBubble(draft.imFollowingButtonText),
        const SizedBox(height: 8),
      ],
      _buildIncomingBubble(
        imageWidget: widget.selectedImage == null
            ? null
            : ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(
                  widget.selectedImage!,
                  height: 60,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
        text: draft?.dmMessage ?? '',
        actionButtons: draft?.dmLink.isNotEmpty == true
            ? [
                _buildPillActionButton(
                  draft?.dmLinkTitle.isNotEmpty == true
                      ? draft!.dmLinkTitle
                      : 'Open Link',
                ),
              ]
            : const [],
      ),
      const SizedBox(height: 8),
    ];

    return Container(
      color: Colors.white,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: _buildPhoneStatusBar(isDarkText: true),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: conversation,
              ),
            ),
          ),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: Colors.grey.shade200, width: 1),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: Color(0xFFF3F4F6),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.camera_alt_outlined,
                    size: 13,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'Message...',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 10,
                      color: Colors.grey,
                    ),
                  ),
                ),
                const Icon(Icons.image_outlined, size: 14, color: Colors.grey),
                const SizedBox(width: 6),
                const Icon(
                  Icons.chat_bubble_outline,
                  size: 14,
                  color: Colors.grey,
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.add_circle_outline,
                  size: 14,
                  color: Colors.grey,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIncomingBubble({
    Widget? imageWidget,
    required String text,
    List<Widget>? actionButtons,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 20,
          height: 20,
          margin: const EdgeInsets.only(top: 2),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            image: DecorationImage(
              image: AssetImage('assets/images/user_avatar.png'),
              fit: BoxFit.cover,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (imageWidget != null) ...[
                  imageWidget,
                  const SizedBox(height: 6),
                ],
                Text(
                  text,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 9.5,
                    color: Colors.black87,
                    height: 1.3,
                  ),
                ),
                if (actionButtons != null && actionButtons.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  ...actionButtons,
                ],
              ],
            ),
          ),
        ),
        const SizedBox(width: 24),
      ],
    );
  }

  Widget _buildOutgoingBubble(String text) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF6B4EFF),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          text,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 9.5,
            fontWeight: FontWeight.w500,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _buildPillActionButton(String label) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300, width: 0.8),
      ),
      child: Center(
        child: Text(
          label,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 9,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
      ),
    );
  }

  Widget _buildPhoneStatusBar({required bool isDarkText}) {
    final color = isDarkText ? Colors.black : Colors.white;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          '10:20',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
        Row(
          children: [
            Icon(Icons.signal_cellular_4_bar, size: 10, color: color),
            const SizedBox(width: 3),
            Icon(Icons.wifi, size: 10, color: color),
            const SizedBox(width: 3),
            Icon(Icons.battery_full, size: 10, color: color),
          ],
        ),
      ],
    );
  }
}
