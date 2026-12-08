import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:snaapii/widgets/app_back_icon.dart';
import '../../../widgets/custom_button.dart';
import '../../../services/campaign_api.dart';
import '../../../services/auth_api.dart';
import '../../../models/campaign_draft.dart';
import 'targeting_1_screen.dart';

class InfluencerScreen extends StatefulWidget {
  const InfluencerScreen({super.key});

  @override
  State<InfluencerScreen> createState() => _InfluencerScreenState();
}

class _InfluencerScreenState extends State<InfluencerScreen> {
  final TextEditingController _budgetController = TextEditingController();
  final TextEditingController _followersController = TextEditingController();
  List<Map<String, dynamic>> _rateCards = const [];
  Map<String, dynamic>? _selectedRateCard;
  bool _loadingRates = true;
  String? _rateError;

  int _numberOfInfluencers = 0;
  int _reelsCount = 0;
  int _storyCount = 0;
  int _postCount = 0;

  @override
  void dispose() {
    _budgetController.dispose();
    _followersController.dispose();
    super.dispose();
  }

  int get _totalBudget {
    final int budgetPerInfluencer = int.tryParse(_budgetController.text) ?? 0;
    return _numberOfInfluencers * budgetPerInfluencer;
  }

  num get _minimumRecommendedBudget {
    final rate = _selectedRateCard;
    if (rate == null) return 0;
    num price(String key) => num.tryParse(rate[key]?.toString() ?? '') ?? 0;
    return (_reelsCount * price('reel_price')) +
        (_storyCount * price('story_price')) +
        (_postCount * price('post_price'));
  }

  @override
  void initState() {
    super.initState();
    final draft = CampaignDraft.current;
    _numberOfInfluencers = draft.creatorCount;
    _reelsCount = draft.reels;
    _storyCount = draft.stories;
    _postCount = draft.posts;
    if (draft.minimumFollowers > 0) {
      _followersController.text = draft.minimumFollowers.toString();
    }
    if (draft.budgetPerInfluencer > 0) {
      _budgetController.text = draft.budgetPerInfluencer.toString();
    }
    _loadRateCard();
  }

  Future<void> _loadRateCard() async {
    setState(() {
      _loadingRates = true;
      _rateError = null;
    });
    try {
      final cards = await CampaignApi.rateCard();
      if (mounted) {
        setState(() {
          _rateCards = cards;
          _selectedRateCard = null;
          for (final card in cards) {
            if (card['minimum_followers'].toString() ==
                _followersController.text.trim()) {
              _selectedRateCard = card;
            }
          }
        });
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _rateError = error.message);
    } finally {
      if (mounted) setState(() => _loadingRates = false);
    }
  }

  Future<void> _continueToTargeting() async {
    FocusScope.of(context).unfocus();
    final budget = num.tryParse(_budgetController.text.trim()) ?? 0;
    final hasDeliverable = _reelsCount + _storyCount + _postCount > 0;
    String? message;
    if (_selectedRateCard == null) {
      message = _loadingRates
          ? 'Please wait for campaign rates to load.'
          : 'Enter an available minimum follower count: ${_rateCards.map((card) => card['minimum_followers']).join(', ')}.';
    } else if (_numberOfInfluencers <= 0) {
      message = 'Choose at least one creator.';
    } else if (!hasDeliverable) {
      message = 'Choose at least one deliverable.';
    } else if (budget <= 0) {
      message = 'Enter a budget per influencer.';
    }
    if (message != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      return;
    }
    if (budget < _minimumRecommendedBudget) {
      final minimum = _minimumRecommendedBudget % 1 == 0
          ? _minimumRecommendedBudget.toStringAsFixed(0)
          : _minimumRecommendedBudget.toStringAsFixed(2);
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Budget Below Minimum'),
          content: Text(
            'The minimum recommended budget for this campaign is ₹$minimum per influencer.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }
    final draft = CampaignDraft.current;
    draft.minimumFollowers =
        int.tryParse(_selectedRateCard!['minimum_followers'].toString()) ?? 0;
    draft.creatorCount = _numberOfInfluencers;
    draft.reels = _reelsCount;
    draft.stories = _storyCount;
    draft.posts = _postCount;
    draft.budgetPerInfluencer = budget;
    Get.to(() => const Targeting1Screen());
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
        body: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          behavior: HitTestBehavior.opaque,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SizedBox.expand(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 37),

                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8.0),
                            child: Row(
                              children: [
                                GestureDetector(
                                  onTap: () => Get.back(),
                                  child: const AppBackIcon(),
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  'Influencer',
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 24,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF6B4EFF),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),

                          const Text(
                            'Step 2 of 4',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF8E8E93),
                            ),
                          ),
                          const SizedBox(height: 12),

                          Row(
                            children: [
                              _buildStepCircle('1', isActive: true),
                              Expanded(
                                child: Container(
                                  height: 4,
                                  color: const Color(0xFF9E8EFE),
                                ),
                              ),
                              _buildStepCircle('2', isActive: true),
                              Expanded(
                                child: Container(
                                  height: 4,
                                  color: const Color(0xFF9E8EFE),
                                ),
                              ),
                              _buildStepCircle('3', isActive: false),
                              Expanded(
                                child: Container(
                                  height: 4,
                                  color: const Color(0xFFEBE8FC),
                                ),
                              ),
                              _buildStepCircle('4', isActive: false),
                            ],
                          ),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: 20),

                              _buildLabel('Minimum Followers'),
                              _buildFollowerSlabField(),
                              const SizedBox(height: 24),

                              _buildLabel('Number of Influencer'),
                              _buildCounterField(
                                value: _numberOfInfluencers,
                                onDecrement: () {
                                  if (_numberOfInfluencers > 0) {
                                    setState(() => _numberOfInfluencers--);
                                  }
                                },
                                onIncrement: () {
                                  setState(() => _numberOfInfluencers++);
                                },
                              ),
                              const SizedBox(height: 24),

                              _buildLabel('Deliverable by Influencer'),
                              _buildDeliverablesCard(),
                              const SizedBox(height: 24),

                              _buildLabel('Budget per Influencer'),
                              _buildBudgetField(
                                controller: _budgetController,
                                hintText: 'Amount',
                                onChanged: (_) => setState(() {}),
                              ),
                              const SizedBox(height: 8),

                              Text(
                                'Total Budget: ₹ $_totalBudget',
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF8E8E93),
                                ),
                              ),
                              const SizedBox(height: 40),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                      child: CustomButton(
                        text: 'Next',
                        isGradient: true,
                        width: double.infinity,
                        onTap: _continueToTargeting,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFollowerSlabField() => Container(
    height: 52,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: const Color(0xFFD6C8FF), width: 1.5),
    ),
    child: _loadingRates
        ? const Center(
            child: SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        : _rateCards.isEmpty
        ? InkWell(
            onTap: _loadRateCard,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _rateError ?? 'No follower slabs available. Tap to retry.',
              ),
            ),
          )
        : TextField(
            controller: _followersController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              hintText: 'Enter minimum followers',
              border: InputBorder.none,
            ),
            onChanged: (value) => setState(() {
              _selectedRateCard = null;
              final followers = int.tryParse(value);
              for (final card in _rateCards) {
                if (int.tryParse(card['minimum_followers'].toString()) ==
                    followers) {
                  _selectedRateCard = card;
                  break;
                }
              }
            }),
          ),
  );

  Widget _buildStepCircle(String step, {required bool isActive}) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isActive ? const Color(0xFF9E8EFE) : const Color(0xFFEBE8FC),
      ),
      child: Center(
        child: Text(
          step,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: 'Poppins',
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Color(0xFF666666),
        ),
      ),
    );
  }

  Widget _buildCounterField({
    required int value,
    required VoidCallback onDecrement,
    required VoidCallback onIncrement,
  }) {
    return Container(
      height: 56,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFD6C8FF), width: 1.5),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          GestureDetector(
            onTap: onDecrement,
            behavior: HitTestBehavior.opaque,
            child: const Padding(
              padding: EdgeInsets.all(8.0),
              child: Icon(Icons.remove, color: Colors.black, size: 20),
            ),
          ),
          const SizedBox(width: 16),
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFEBE8FC),
              border: Border.all(color: const Color(0xFFD6C8FF), width: 1.5),
            ),
            child: Center(
              child: Text(
                value.toString(),
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Colors.black,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          GestureDetector(
            onTap: onIncrement,
            behavior: HitTestBehavior.opaque,
            child: const Padding(
              padding: EdgeInsets.all(8.0),
              child: Icon(Icons.add, color: Colors.black, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeliverableRow(
    String label,
    int count,
    VoidCallback onDecrement,
    VoidCallback onIncrement,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF333333),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                onTap: onDecrement,
                behavior: HitTestBehavior.opaque,
                child: const Padding(
                  padding: EdgeInsets.all(8.0),
                  child: Icon(Icons.remove, color: Colors.black, size: 20),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFEBE8FC),
                  border: Border.all(
                    color: const Color(0xFFD6C8FF),
                    width: 1.5,
                  ),
                ),
                child: Center(
                  child: Text(
                    count.toString(),
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Colors.black,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              GestureDetector(
                onTap: onIncrement,
                behavior: HitTestBehavior.opaque,
                child: const Padding(
                  padding: EdgeInsets.all(8.0),
                  child: Icon(Icons.add, color: Colors.black, size: 20),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDeliverablesCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD6C8FF), width: 1.5),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildDeliverableRow(
            'Reels',
            _reelsCount,
            () {
              if (_reelsCount > 0) {
                setState(() => _reelsCount--);
              }
            },
            () {
              setState(() => _reelsCount++);
            },
          ),
          const Divider(color: Color(0xFFEBE8FC), height: 16),
          _buildDeliverableRow(
            'Story',
            _storyCount,
            () {
              if (_storyCount > 0) {
                setState(() => _storyCount--);
              }
            },
            () {
              setState(() => _storyCount++);
            },
          ),
          const Divider(color: Color(0xFFEBE8FC), height: 16),
          _buildDeliverableRow(
            'Post',
            _postCount,
            () {
              if (_postCount > 0) {
                setState(() => _postCount--);
              }
            },
            () {
              setState(() => _postCount++);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildBudgetField({
    required TextEditingController controller,
    required String hintText,
    required ValueChanged<String> onChanged,
  }) {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFD6C8FF), width: 1.5),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          const Text(
            '₹',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.black,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              onChanged: onChanged,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 21,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 18,
                  color: Colors.black,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
