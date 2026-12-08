import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:flutter_cashfree_pg_sdk/api/cferrorresponse/cferrorresponse.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpayment/cfwebcheckoutpayment.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpaymentgateway/cfpaymentgatewayservice.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfsession/cfsession.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfenums.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfexceptions.dart';
import 'package:snaapii/widgets/app_back_icon.dart';

import '../../../widgets/custom_button.dart';
import 'my_campaign_2_screen.dart';
import '../../../models/campaign_draft.dart';
import '../../../services/campaign_api.dart';
import '../../../services/auth_api.dart';

class PublishCampaignScreen extends StatefulWidget {
  const PublishCampaignScreen({super.key});

  @override
  State<PublishCampaignScreen> createState() => _PublishCampaignScreenState();
}

class _PublishCampaignScreenState extends State<PublishCampaignScreen> {
  static const num _snaapiiPlatformFee = 499;
  static const num _cashfreeProcessingCharge = 10.22;
  static const num _cashfreeGst = 1.84;
  static const num _totalPaymentCharges =
      _snaapiiPlatformFee + _cashfreeProcessingCharge + _cashfreeGst;

  bool _isAgreed = false;
  bool _isPublishing = false;
  bool _checkPaymentOnly = false;
  String? _checkoutOrderId;
  Object? _campaignId;
  num? _campaignBudget;
  Map<String, dynamic>? _paymentOrder;
  final CFPaymentGatewayService _cashfree = CFPaymentGatewayService();

  num? _asNumber(dynamic value) => num.tryParse(value?.toString() ?? '');

  String _money(dynamic value) {
    final amount = _asNumber(value);
    return amount == null ? '—' : '₹ ${amount.toStringAsFixed(2)}';
  }

  Future<void> _payNow() async {
    if (_isPublishing) return;
    if (_checkPaymentOnly) {
      await _refreshPaymentStatus(poll: true);
      return;
    }
    if (_campaignId == null && !_isAgreed) {
      _notice('Please accept the terms and conditions.');
      return;
    }
    final draft = CampaignDraft.current;
    if (_campaignId == null &&
        (draft.name.isEmpty ||
            draft.deadline.isEmpty ||
            draft.creatorCount <= 0 ||
            draft.budgetPerInfluencer <= 0)) {
      _notice('Please complete the campaign details before publishing.');
      return;
    }
    var checkoutOpened = false;
    setState(() {
      _isPublishing = true;
      _campaignBudget ??= draft.totalBudget;
    });
    try {
      if (_campaignId == null) {
        final created = await CampaignApi.create(draft, status: 'pending');
        final id = created['id'] ?? created['campaign_id'];
        if (id == null || id.toString().isEmpty) {
          throw const ApiException(
            'Campaign was created, but the backend did not return its ID. Refresh your campaigns before retrying payment.',
          );
        }
        _campaignId = id;
        _campaignBudget =
            _asNumber(created['total_budget']) ??
            _asNumber(created['campaign_budget']) ??
            _campaignBudget ??
            draft.totalBudget;
        draft.clear();
      }

      if (!mounted) return;
      _checkPaymentOnly = true;
      final order = await CampaignApi.createPaymentOrder(_campaignId!);
      if (!mounted) return;
      final orderId = (order['cashfree_order_id'] ?? order['order_id'])
          ?.toString();
      final paymentSessionId = order['payment_session_id']?.toString();
      if (orderId == null ||
          orderId.isEmpty ||
          paymentSessionId == null ||
          paymentSessionId.isEmpty) {
        throw const ApiException(
          'The backend did not return a Cashfree order and payment session. Please try again.',
        );
      }
      _paymentOrder = order;
      _campaignBudget ??=
          _asNumber(order['total_budget']) ??
          _asNumber(order['campaign_budget']);
      if (mounted) setState(() {});

      final session = CFSessionBuilder()
          .setEnvironment(CFEnvironment.SANDBOX)
          .setOrderId(orderId)
          .setPaymentSessionId(paymentSessionId)
          .build();
      final checkout = CFWebCheckoutPaymentBuilder()
          .setSession(session)
          .build();
      _cashfree.setCallback(_onCashfreeSuccess, _onCashfreeError);
      _checkoutOrderId = orderId;
      _cashfree.doPayment(checkout);
      checkoutOpened = true;
    } on ApiException catch (error) {
      if (mounted) _notice(error.message);
      if (_campaignId != null) {
        await _refreshPaymentStatus();
      }
    } on CFException catch (error) {
      _checkoutOrderId = null;
      if (mounted) {
        _notice('Cashfree checkout could not be opened: ${error.message}');
      }
      if (_campaignId != null) {
        await _refreshPaymentStatus();
      }
    } finally {
      if (mounted && !checkoutOpened) setState(() => _isPublishing = false);
    }
  }

  void _onCashfreeSuccess(String orderId) {
    _handleCheckoutResult(
      orderId,
      'Cashfree checkout finished. Confirming payment…',
    );
  }

  void _onCashfreeError(CFErrorResponse error, String orderId) {
    final code = error.getCode()?.toLowerCase() ?? '';
    final message = error.getMessage()?.toLowerCase() ?? '';
    final wasCancelled = code.contains('cancel') || message.contains('cancel');
    final reportedOrderId = orderId.isEmpty || orderId == 'order_id_not_found'
        ? _checkoutOrderId
        : orderId;
    if (reportedOrderId == null) return;
    _handleCheckoutResult(
      reportedOrderId,
      wasCancelled
          ? 'Checkout was cancelled. Checking payment status…'
          : 'Checkout did not complete. Checking payment status…',
    );
  }

  Future<void> _handleCheckoutResult(String orderId, String message) async {
    if (!mounted || _checkoutOrderId != orderId) return;
    _checkoutOrderId = null;
    _notice(message);
    await _refreshPaymentStatus(poll: true);
  }

  Future<void> _refreshPaymentStatus({bool poll = false}) async {
    final campaignId = _campaignId;
    if (!mounted || campaignId == null) return;
    setState(() => _isPublishing = true);

    String? status;
    try {
      status = await CampaignApi.paymentStatus(campaignId, poll: poll);
    } on ApiException {
      if (!mounted) return;
      setState(() => _isPublishing = false);
      await _showPaymentStatus(
        title: 'Could not confirm payment',
        message:
            'Payment status is temporarily unavailable. Check again to refresh this payment.',
        canPayAgain: false,
      );
      return;
    }
    if (!mounted) return;

    final failed = const {'FAILED', 'CANCELLED', 'CANCELED'}.contains(status);
    final noOrder = status == 'UNPAID' && _paymentOrder == null;
    setState(() {
      _isPublishing = false;
      if (failed || noOrder) {
        _checkPaymentOnly = false;
        _paymentOrder = null;
      }
    });

    if (const {'SUCCESS', 'PAID', 'COMPLETED'}.contains(status)) {
      await _showPaymentSuccess();
    } else if (failed) {
      await _showPaymentStatus(
        title: status == 'FAILED' ? 'Payment failed' : 'Payment cancelled',
        message:
            'The backend reports that this payment was not completed. You can try again.',
        canPayAgain: true,
      );
    } else if (!noOrder) {
      await _showPaymentStatus(
        title: 'Payment pending',
        message:
            'The backend has not confirmed this payment yet. Check again for the latest status.',
        canPayAgain: false,
      );
    }
  }

  Future<void> _showPaymentSuccess() async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        child: Container(
          width: 390,
          padding: const EdgeInsets.fromLTRB(26, 28, 26, 24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: const Color(0xFF2EA4F2), width: 2.5),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 92,
                height: 92,
                decoration: const BoxDecoration(
                  color: Color(0xFFE5FFE9),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Container(
                  width: 62,
                  height: 62,
                  decoration: const BoxDecoration(
                    color: Color(0xFF4BCB7A),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: Colors.white,
                    size: 46,
                    weight: 3,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Payment Successful!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: Colors.black,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFCDE8B8),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Text(
                  'Campaign Pending',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Colors.black,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              RichText(
                textAlign: TextAlign.center,
                text: const TextSpan(
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    height: 1.45,
                    color: Color(0xFF777777),
                  ),
                  children: [
                    TextSpan(text: 'Your campaign will be live within '),
                    TextSpan(
                      text: '12-24 hours',
                      style: TextStyle(color: Color(0xFF6B4EFF)),
                    ),
                    TextSpan(text: ' after review'),
                  ],
                ),
              ),
              const SizedBox(height: 26),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                    Get.offAll(
                      () => const MyCampaign2Screen(initialTab: 'Pending'),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.black,
                    side: const BorderSide(color: Color(0xFF6B4EFF), width: 1),
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: const Text('Okay'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showPaymentStatus({
    required String title,
    required String message,
    required bool canPayAgain,
  }) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _payNow();
            },
            child: Text(canPayAgain ? 'Try Again' : 'Check Again'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
            },
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _notice(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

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
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SizedBox.expand(
              child: Column(
                children: [
                  const SizedBox(height: 37),

                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16.0,
                      vertical: 8.0,
                    ),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: () => Get.back(),
                          child: const AppBackIcon(),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Publish Campaign',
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
                  const SizedBox(height: 12),

                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFF9F8FF),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFFEBE8FC),
                                width: 1.5,
                              ),
                            ),
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Image.asset(
                                      'assets/images/create_compaign_icon.png',
                                      width: 24,
                                      height: 24,
                                      color: const Color(0xFF9E8EFE),
                                    ),
                                    const SizedBox(width: 8),
                                    const Text(
                                      'Campaign',
                                      style: TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF9E8EFE),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                _buildDashedDivider(),
                                const SizedBox(height: 16),
                                _buildFeeRow(
                                  'Primary Fee',
                                  _money(_snaapiiPlatformFee),
                                ),
                                const SizedBox(height: 8),
                                _buildFeeRow(
                                  'Fee',
                                  _money(
                                    _cashfreeProcessingCharge + _cashfreeGst,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                const Divider(
                                  color: Color(0xFFD6C8FF),
                                  thickness: 2,
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Total to Pay',
                                      style: TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.black,
                                      ),
                                    ),
                                    Text(
                                      _money(_totalPaymentCharges),
                                      style: TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFF9F8FF),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFFEBE8FC),
                                width: 1.5,
                              ),
                            ),
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Promotional Code',
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.black87,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Container(
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: const Color(0xFFD6C8FF),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Expanded(
                                        child: TextField(
                                          style: TextStyle(
                                            fontFamily: 'Poppins',
                                            fontSize: 14,
                                            color: Colors.black,
                                          ),
                                          decoration: InputDecoration(
                                            hintText:
                                                'Have a promotional code?',
                                            hintStyle: TextStyle(
                                              fontFamily: 'Poppins',
                                              fontSize: 14,
                                              color: Color(0xFFB3B3B3),
                                            ),
                                            contentPadding:
                                                EdgeInsets.symmetric(
                                                  horizontal: 16,
                                                  vertical: 12,
                                                ),
                                            border: InputBorder.none,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        width: 1.5,
                                        height: 34,
                                        color: const Color(0xFFD6C8FF),
                                      ),
                                      TextButton(
                                        onPressed: () {},
                                        child: const Text(
                                          'Apply',
                                          style: TextStyle(
                                            fontFamily: 'Poppins',
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.black,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),

                          Row(
                            children: [
                              GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _isAgreed = !_isAgreed;
                                  });
                                },
                                child: Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: const Color(0xFF20484F),
                                      width: 2,
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: _isAgreed
                                      ? Image.asset(
                                          "assets/images/checkbox.png",
                                        )
                                      : null,
                                ),
                              ),
                              const SizedBox(width: 12),
                              const Text(
                                'I Agree with the term & Condition Policy',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF888888),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    child: CustomButton(
                      text: _isPublishing
                          ? (_paymentOrder == null
                                ? 'Preparing Secure Checkout...'
                                : 'Checking Payment...')
                          : _checkPaymentOnly
                          ? 'Check Payment Status'
                          : 'Pay Now',
                      isGradient: true,
                      width: double.infinity,
                      onTap: () {
                        if (!_isPublishing) _payNow();
                      },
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

  Widget _buildFeeRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 16.0),
          child: Text(
            label,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Color(0xFF666666),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 16.0),
          child: Text(
            value,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDashedDivider() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final boxWidth = constraints.constrainWidth();
        const dashWidth = 6.0;
        const dashHeight = 1.0;
        final dashCount = (boxWidth / (2 * dashWidth)).floor();
        return Flex(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          direction: Axis.horizontal,
          children: List.generate(dashCount, (_) {
            return const SizedBox(
              width: dashWidth,
              height: dashHeight,
              child: DecoratedBox(
                decoration: BoxDecoration(color: Color(0xFFC0B3FF)),
              ),
            );
          }),
        );
      },
    );
  }
}
