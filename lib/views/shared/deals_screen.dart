import 'dart:convert';

import 'package:file_selector/file_selector.dart' show XTypeGroup, openFile;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_cashfree_pg_sdk/api/cferrorresponse/cferrorresponse.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpayment/cfwebcheckoutpayment.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpaymentgateway/cfpaymentgatewayservice.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfsession/cfsession.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfenums.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfexceptions.dart';
import 'package:snaapii/widgets/app_back_icon.dart';

import '../../services/auth_api.dart';
import '../../services/collaboration_api.dart';
import '../../services/home_api.dart';
import '../../services/profile_api.dart';
import '../../services/search_api.dart';
import '../../widgets/chat_avatar.dart';
import '../../widgets/creator_widget/submit_final_link_dialog.dart';
import 'chat_video_screen.dart';
import 'deal_agreement_screen.dart';

class DealsScreen extends StatefulWidget {
  const DealsScreen({super.key, required this.isCreator});
  final bool isCreator;

  @override
  State<DealsScreen> createState() => _DealsScreenState();
}

class _DealsScreenState extends State<DealsScreen> {
  List<Map<String, dynamic>> _deals = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final deals = await CollaborationApi.deals();
      if (mounted) setState(() => _deals = deals);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Collaborations'),
      foregroundColor: const Color(0xFF6B4EFF),
      backgroundColor: Colors.white,
      elevation: 0,
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? _StateCard(message: _error!, onRetry: _load)
          : _deals.isEmpty
          ? const _StateCard(message: 'No collaborations yet.')
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _deals.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, index) => _card(_deals[index]),
            ),
    ),
  );

  Widget _card(Map<String, dynamic> deal) {
    final id = int.tryParse((deal['id'] ?? deal['deal_id']).toString());
    final partner = widget.isCreator
        ? deal['brand_name']?.toString() ?? 'Brand'
        : deal['creator_name']?.toString() ?? 'Creator';
    final status =
        deal['deal_status']?.toString().replaceAll('_', ' ') ?? 'pending';
    final amount =
        deal['agreed_amount'] ?? deal['offered_amount'] ?? deal['amount'];
    return Card(
      child: ListTile(
        enabled: id != null,
        onTap: id == null
            ? null
            : () async {
                await Get.to(
                  () => DealConversationScreen(
                    key: ValueKey('deal-$id'),
                    dealId: id,
                    expectedCampaignId: int.tryParse(
                      deal['campaign_id']?.toString() ?? '',
                    ),
                    isCreator: widget.isCreator,
                  ),
                );
                _load();
              },
        leading: CircleAvatar(
          child: Text(partner.substring(0, 1).toUpperCase()),
        ),
        title: Text(deal['campaign_name']?.toString() ?? 'Campaign'),
        subtitle: Text(
          '$partner · ${status[0].toUpperCase()}${status.substring(1)}',
        ),
        trailing: amount == null
            ? const Icon(Icons.chevron_right)
            : Text('₹$amount'),
      ),
    );
  }
}

class DealConversationScreen extends StatefulWidget {
  const DealConversationScreen({
    super.key,
    required this.dealId,
    this.expectedCampaignId,
    required this.isCreator,
    this.brandPhotos = const [],
  });
  final int dealId;
  final int? expectedCampaignId;
  final bool isCreator;
  final List<String?> brandPhotos;

  @override
  State<DealConversationScreen> createState() => _DealConversationScreenState();
}

enum _ChatAttachment { camera, gallery, submitLink }

enum _AgreementEntry { signed, accepted, dismissed }

class _DealConversationScreenState extends State<DealConversationScreen> {
  static const _attachmentTypes = {
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
    'gif': 'image/gif',
    'mp4': 'video/mp4',
    'mov': 'video/quicktime',
    'webm': 'video/webm',
    'mp3': 'audio/mpeg',
    'm4a': 'audio/mp4',
    'aac': 'audio/aac',
    'wav': 'audio/wav',
  };

  final _message = TextEditingController();
  final _scroll = ScrollController();
  final _picker = ImagePicker();
  final CFPaymentGatewayService _cashfree = CFPaymentGatewayService();
  Map<String, dynamic>? _detail;
  Map<String, dynamic> _partnerProfile = const {};
  List<Map<String, dynamic>> _messages = const [];
  bool _loading = true;
  bool _sending = false;
  bool _pickingMedia = false;
  bool _uploadingMedia = false;
  bool _attachmentMenuOpen = false;
  bool _showFinalLinkForm = false;
  bool _checkedAgreementOnEntry = false;
  int _loadVersion = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _message.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant DealConversationScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dealId != widget.dealId ||
        oldWidget.expectedCampaignId != widget.expectedCampaignId ||
        oldWidget.isCreator != widget.isCreator) {
      _message.clear();
      _showFinalLinkForm = false;
      _checkedAgreementOnEntry = false;
      _load();
    }
  }

  Future<void> _load({bool keepConversationVisible = false}) async {
    final requestedDealId = widget.dealId;
    final version = ++_loadVersion;
    if (!keepConversationVisible) {
      setState(() {
        _loading = true;
        _error = null;
        _detail = null;
        _partnerProfile = const {};
        _messages = const [];
      });
    }
    try {
      final detail = await CollaborationApi.deal(requestedDealId);
      if (!mounted || version != _loadVersion) return;
      final deal = detail['deal'] is Map
          ? Map<String, dynamic>.from(detail['deal'] as Map)
          : const <String, dynamic>{};
      final returnedDealId = int.tryParse(
        (deal['id'] ?? deal['deal_id'])?.toString() ?? '',
      );
      if (returnedDealId == null) {
        throw const ApiException(
          'The backend response is missing the collaboration ID. Refresh and try again.',
        );
      }
      if (returnedDealId != requestedDealId) {
        throw const ApiException(
          'The backend returned another collaboration. Refresh and try again.',
        );
      }
      final returnedCampaignId = int.tryParse(
        deal['campaign_id']?.toString() ?? '',
      );
      if (widget.expectedCampaignId != null &&
          returnedCampaignId != widget.expectedCampaignId) {
        throw const ApiException(
          'This conversation does not match the selected campaign. Refresh and try again.',
        );
      }
      if (!_checkedAgreementOnEntry) {
        final entry = await _checkChatAgreement(
          requestedDealId,
          version,
          deal,
          detail['campaign'],
        );
        if (!mounted || version != _loadVersion) return;
        if (entry == _AgreementEntry.dismissed) {
          final route = ModalRoute.of(context);
          if (route?.isCurrent == true && route?.isFirst == false) {
            Navigator.of(context).pop();
            return;
          }
          throw const ApiException(
            'The agreement must be signed before opening the chat.',
          );
        }
        _checkedAgreementOnEntry = true;
        if (entry == _AgreementEntry.accepted) {
          await _load();
          return;
        }
      }
      final messages = await CollaborationApi.messages(requestedDealId);
      final mismatchedMessage = messages.any((message) {
        final messageDealId = int.tryParse(
          message['deal_id']?.toString() ?? '',
        );
        return messageDealId != null && messageDealId != requestedDealId;
      });
      if (mismatchedMessage) {
        throw const ApiException(
          'The backend returned messages from another collaboration. Refresh and try again.',
        );
      }
      for (final key in const ['latest_offer', 'payment', 'submission']) {
        final value = detail[key];
        if (value is Map) {
          final relatedDealId = int.tryParse(
            value['deal_id']?.toString() ?? '',
          );
          if (relatedDealId != null && relatedDealId != requestedDealId) {
            throw const ApiException(
              'The backend returned another collaboration’s offer or payment. Refresh and try again.',
            );
          }
        }
      }
      var partnerProfile = keepConversationVisible
          ? _partnerProfile
          : const <String, dynamic>{};
      if (widget.isCreator) {
        final campaign = detail['campaign'];
        final brandId = deal['brand_user_id']?.toString().trim();
        final brandName =
            (deal['brand_name'] ??
                    (campaign is Map ? campaign['brand_name'] : null))
                ?.toString()
                .trim();
        final hasBrandPhoto = [
          ...widget.brandPhotos,
          ...ChatAvatar.brandPhotos(deal),
          if (campaign is Map) ...ChatAvatar.brandPhotos(campaign),
        ].whereType<String>().isNotEmpty;
        if (!keepConversationVisible &&
            !hasBrandPhoto &&
            brandId != null &&
            brandName != null) {
          try {
            partnerProfile = await SearchApi.brandById(
              brandId,
              name: brandName,
            );
          } on ApiException {
            // Keep the conversation available with the brand initial.
          }
        }
      } else {
        final creatorId = deal['creator_user_id']?.toString();
        if (creatorId != null && creatorId.isNotEmpty) {
          try {
            partnerProfile = await ProfileApi.creatorById(creatorId);
          } on ApiException {
            // The conversation itself remains usable without profile metadata.
          }
        }
      }
      if (mounted && version == _loadVersion) {
        setState(() {
          _detail = detail;
          _partnerProfile = partnerProfile;
          _messages = messages;
        });
        await CollaborationApi.rememberChatViewed(
          requestedDealId,
          deal[widget.isCreator ? 'creator_user_id' : 'brand_user_id']
              ?.toString(),
          messages,
        );
      }
    } on ApiException catch (error) {
      if (mounted && version == _loadVersion) {
        if (keepConversationVisible) {
          _notice('Could not refresh the conversation. ${error.message}');
        } else {
          setState(() => _error = error.message);
        }
      }
    } finally {
      if (!keepConversationVisible && mounted && version == _loadVersion) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _send() async {
    final text = _message.text.trim();
    if (text.isEmpty || _sending || _chatLocked) return;
    final dealId = widget.dealId;
    final sent = await _run(() => CollaborationApi.sendMessage(dealId, text));
    if (sent &&
        mounted &&
        widget.dealId == dealId &&
        _message.text.trim() == text) {
      _message.clear();
    }
  }

  Future<void> _offer({bool counter = false}) async {
    final requestedDealId = widget.dealId;
    final currentDeal = _detail?['deal'];
    if (currentDeal is! Map ||
        int.tryParse(
              (currentDeal['id'] ?? currentDeal['deal_id']).toString(),
            ) !=
            requestedDealId) {
      _notice(
        'This offer is not attached to the selected collaboration. Refresh and try again.',
      );
      return;
    }
    final amount = TextEditingController();
    final note = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          counter ? 'Counter Offer' : 'Make an offer',
          textAlign: TextAlign.center,
        ),
        backgroundColor: const Color(0xFFF4EAFE),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Your Offer Amount',
                prefixText: '₹ ',
              ),
            ),
            TextField(
              controller: note,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Message (optional)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              final parsed = num.tryParse(amount.text.trim());
              if (parsed == null || parsed <= 0) return;
              Navigator.pop(dialogContext);
              if (!mounted || widget.dealId != requestedDealId) return;
              await _run(
                () => CollaborationApi.makeOffer(
                  dealId: requestedDealId,
                  amount: parsed,
                  message: note.text,
                ),
              );
            },
            child: const Text('Send Offer'),
          ),
        ],
      ),
    );
    amount.dispose();
    note.dispose();
  }

  Future<void> _submitLinks(List<String> links) async {
    final deal = _detail?['deal'];
    if (deal is! Map ||
        !const {
          'payment_secured',
          'video_submitted',
        }.contains(deal['deal_status'])) {
      _notice('You can submit links after the campaign payment is secured.');
      return;
    }
    final dealId = widget.dealId;
    final submitted = await _run(
      () => CollaborationApi.submitLinks(dealId, links),
    );
    if (submitted && mounted && widget.dealId == dealId) {
      setState(() => _showFinalLinkForm = false);
    }
  }

  Future<void> _disapprove() async {
    final reason = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Request changes'),
        content: TextField(
          controller: reason,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Reason (optional)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await _run(
                () => CollaborationApi.disapproveLinks(
                  widget.dealId,
                  reason: reason.text,
                ),
              );
            },
            child: const Text('Send request'),
          ),
        ],
      ),
    );
    reason.dispose();
  }

  Future<bool> _run(
    Future<void> Function() action, {
    bool isMediaUpload = false,
  }) async {
    if (_sending || _chatLocked) return false;
    final dealId = widget.dealId;
    setState(() {
      _sending = true;
      _uploadingMedia = isMediaUpload;
    });
    try {
      await action();
      if (mounted && widget.dealId == dealId && !_loading) {
        await _load(keepConversationVisible: true);
      }
      return true;
    } on ApiException catch (error) {
      if (mounted && widget.dealId == dealId) _notice(error.message);
      return false;
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
          _uploadingMedia = false;
        });
      }
    }
  }

  Future<void> _createPaymentOrder() async {
    if (_sending) return;
    final detail = _detail ?? const <String, dynamic>{};
    final deal = detail['deal'] is Map
        ? Map<String, dynamic>.from(detail['deal'] as Map)
        : const <String, dynamic>{};
    final payment = detail['payment'] is Map
        ? Map<String, dynamic>.from(detail['payment'] as Map)
        : const <String, dynamic>{};
    final latestOffer = detail['latest_offer'] is Map
        ? Map<String, dynamic>.from(detail['latest_offer'] as Map)
        : const <String, dynamic>{};
    final creatorAmount = _asNumber(
      deal['agreed_amount'] ??
          payment['amount'] ??
          latestOffer['amount'] ??
          latestOffer['offer_amount'],
    );
    if (creatorAmount == null || creatorAmount <= 0) {
      _notice('The accepted creator payment amount is missing.');
      return;
    }
    final fee =
        _asNumber(
          deal['payment_fee'] ??
              deal['platform_fee'] ??
              deal['fee'] ??
              payment['payment_fee'] ??
              payment['platform_fee'] ??
              payment['service_fee'] ??
              payment['fee'],
        ) ??
        0;
    final total = creatorAmount + fee;
    final agreed = await _showPayoutSummary(
      creatorPayment: creatorAmount,
      fee: fee,
      total: total,
    );
    if (agreed != true || !mounted) return;

    setState(() => _sending = true);
    var checkoutOpened = false;
    try {
      final order = await CollaborationApi.initiatePayment(widget.dealId);
      final orderId =
          (order['orderId'] ?? order['order_id'] ?? order['cf_order_id'])
              ?.toString();
      final paymentSessionId =
          (order['paymentSessionId'] ??
                  order['payment_session_id'] ??
                  order['cf_session_id'])
              ?.toString();
      final orderAmount = _asNumber(order['amount'] ?? order['order_amount']);
      if (orderId == null ||
          orderId.isEmpty ||
          paymentSessionId == null ||
          paymentSessionId.isEmpty) {
        throw const ApiException(
          'The backend did not return the Cashfree order and payment session.',
        );
      }
      if (orderAmount != null && (orderAmount - total).abs() > 0.01) {
        throw ApiException(
          'The backend order is ₹${orderAmount.toStringAsFixed(2)}, but this summary is ₹${total.toStringAsFixed(2)}. Payment was not opened; please check the payment fee setup.',
        );
      }
      final session = CFSessionBuilder()
          .setEnvironment(CFEnvironment.SANDBOX)
          .setOrderId(orderId)
          .setPaymentSessionId(paymentSessionId)
          .build();
      final checkout = CFWebCheckoutPaymentBuilder()
          .setSession(session)
          .build();
      _cashfree.setCallback(_onCashfreeSuccess, _onCashfreeError);
      _cashfree.doPayment(checkout);
      checkoutOpened = true;
    } on ApiException catch (error) {
      if (mounted) _notice(error.message);
    } on CFException catch (error) {
      if (mounted) {
        _notice('Cashfree checkout could not be opened: ${error.message}');
      }
    } catch (_) {
      if (mounted) {
        _notice('Could not start Cashfree checkout. Please try again.');
      }
    } finally {
      if (mounted && !checkoutOpened) setState(() => _sending = false);
    }
  }

  num? _asNumber(Object? value) => num.tryParse(value?.toString() ?? '');

  String _payoutMoney(num amount) {
    final fixed = amount % 1 == 0
        ? amount.toInt().toString()
        : amount.toStringAsFixed(2);
    final parts = fixed.split('.');
    final grouped = parts.first.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    return '₹ ${parts.length == 1 ? grouped : '$grouped.${parts.last}'}';
  }

  Future<bool?> _showPayoutSummary({
    required num creatorPayment,
    required num fee,
    required num total,
  }) => showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      var acceptedTerms = false;
      return StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          top: false,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Spacer(),
                    const Text(
                      'Payout Summary',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF191525),
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.pop(sheetContext, false),
                      icon: const Icon(Icons.close, size: 20),
                    ),
                  ],
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2E7FF),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      _payoutSummaryRow('Creator Payment', creatorPayment),
                      const SizedBox(height: 16),
                      _payoutSummaryRow('Fee', fee),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1, color: Color(0xFFD8C8EC)),
                      ),
                      _payoutSummaryRow('Total', total, bold: true),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Checkbox(
                      value: acceptedTerms,
                      activeColor: const Color(0xFF28A36A),
                      onChanged: (value) =>
                          setSheetState(() => acceptedTerms = value ?? false),
                    ),
                    const Expanded(
                      child: Text.rich(
                        TextSpan(
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 11,
                            color: Color(0xFF77717C),
                          ),
                          children: [
                            TextSpan(text: 'Agree with '),
                            TextSpan(
                              text: 'Term & Condition',
                              style: TextStyle(
                                color: Color(0xFF8E5FE8),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            TextSpan(text: ' and '),
                            TextSpan(
                              text: 'Privacy Policy.',
                              style: TextStyle(
                                color: Color(0xFF8E5FE8),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: acceptedTerms
                            ? const [Color(0xFFB985F4), Color(0xFF615BFF)]
                            : const [Color(0xFFD6C7E9), Color(0xFFBDB7E8)],
                      ),
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: acceptedTerms
                          ? const [
                              BoxShadow(
                                color: Color(0x338A68E6),
                                blurRadius: 12,
                                offset: Offset(0, 5),
                              ),
                            ]
                          : const [],
                    ),
                    child: ElevatedButton(
                      onPressed: acceptedTerms
                          ? () => Navigator.pop(sheetContext, true)
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        disabledBackgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        shape: const StadiumBorder(),
                      ),
                      child: const Text(
                        'Proceed to Payment',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _payoutSummaryRow(String label, num amount, {bool bold = false}) =>
      Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: bold ? 15 : 12,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                color: bold ? const Color(0xFF191525) : const Color(0xFF57525B),
              ),
            ),
          ),
          Text(
            _payoutMoney(amount),
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: bold ? 15 : 12,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF191525),
            ),
          ),
        ],
      );

  void _onCashfreeSuccess(String orderId) {
    _verifyDealPayment(orderId);
  }

  void _onCashfreeError(CFErrorResponse error, String orderId) {
    final code = error.getCode()?.toLowerCase() ?? '';
    final message = error.getMessage()?.toLowerCase() ?? '';
    final cancelled = code.contains('cancel') || message.contains('cancel');
    _verifyDealPayment(orderId, checkoutCancelled: cancelled);
  }

  Future<void> _verifyDealPayment(
    String orderId, {
    bool checkoutCancelled = false,
  }) async {
    if (!mounted) return;
    setState(() => _sending = true);
    try {
      final result = await CollaborationApi.verifyPayment(
        dealId: widget.dealId,
        orderId: orderId,
      );
      await _load();
      if (mounted) {
        final secured = result['secured'] == true;
        _notice(
          secured
              ? 'Payment secured. The backend confirmed the payment.'
              : 'Payment is still pending backend confirmation.',
        );
      }
    } on ApiException {
      await _load();
      if (mounted) {
        _notice(
          checkoutCancelled
              ? 'Checkout was cancelled. Payment is still pending.'
              : 'Payment is not confirmed yet. Its status remains pending.',
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _notice(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  bool get _chatLocked {
    final deal = _detail?['deal'];
    if (deal is! Map) return false;
    final status = deal['deal_status']?.toString().trim().toLowerCase();
    return deal['chat_locked'] == true ||
        const {
          'completed',
          'rejected',
          'declined',
          'cancelled',
          'canceled',
        }.contains(status);
  }

  Future<_AgreementEntry> _checkChatAgreement(
    int dealId,
    int version,
    Map<String, dynamic> deal,
    Object? campaign,
  ) async {
    final dealSignatures = <String, bool>{
      'brand_agreed': ?CollaborationApi.agreementFlag(deal['is_brand_signed']),
      'creator_agreed': ?CollaborationApi.agreementFlag(
        deal['is_creator_signed'],
      ),
    };
    final ownSignature = widget.isCreator ? 'creator_agreed' : 'brand_agreed';
    if (dealSignatures[ownSignature] == true) return _AgreementEntry.signed;

    final agreement = {
      ...await CollaborationApi.agreement(dealId),
      ...dealSignatures,
    };
    if (!mounted ||
        version != _loadVersion ||
        ModalRoute.of(context)?.isCurrent != true) {
      return _AgreementEntry.dismissed;
    }
    final signed = CollaborationApi.agreementSigned(
      agreement,
      isCreator: widget.isCreator,
    );
    if (signed == true) return _AgreementEntry.signed;
    final accepted = await Get.to<bool>(
      () => DealAgreementScreen(
        dealId: dealId,
        isCreator: widget.isCreator,
        initialAgreement: agreement,
        partnerImage: _partnerImage(deal),
        campaignDescription: (campaign is Map ? campaign['description'] : null)
            ?.toString(),
      ),
    );
    return accepted == true
        ? _AgreementEntry.accepted
        : _AgreementEntry.dismissed;
  }

  Future<void> _handleAttachment(_ChatAttachment source) async {
    if (_pickingMedia || _sending || _chatLocked) return;
    if (source == _ChatAttachment.submitLink) {
      FocusScope.of(context).unfocus();
      setState(() => _showFinalLinkForm = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_showFinalLinkForm || !_scroll.hasClients) return;
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      });
      return;
    }
    final dealId = widget.dealId;
    setState(() => _pickingMedia = true);
    try {
      final file = source == _ChatAttachment.camera
          ? await _picker.pickImage(source: ImageSource.camera)
          : widget.isCreator
          ? await openFile(
              acceptedTypeGroups: [
                XTypeGroup(
                  label: 'Photos, videos and audio',
                  extensions: _attachmentTypes.keys.toList(),
                  mimeTypes: const ['image/*', 'video/*', 'audio/*'],
                  uniformTypeIdentifiers: const [
                    'public.image',
                    'public.movie',
                    'public.audio',
                  ],
                ),
              ],
            )
          : await _picker.pickMedia();
      if (file == null || !mounted || widget.dealId != dealId || _chatLocked) {
        return;
      }
      final type = _attachmentTypes[file.name.split('.').last.toLowerCase()];
      if (type == null) {
        _notice(
          widget.isCreator
              ? 'Choose a supported photo, video, or audio file.'
              : 'Choose a JPG, PNG, WebP, GIF, MP4, MOV, or WebM file.',
        );
        return;
      }
      final length = await file.length();
      if (!mounted || widget.dealId != dealId || _chatLocked) return;
      if (length == 0 || length > 50 * 1024 * 1024) {
        _notice(
          length == 0
              ? 'Choose a file that is not empty.'
              : 'Choose a file up to 50 MB.',
        );
        return;
      }
      await _run(
        () => CollaborationApi.sendMedia(
          dealId: dealId,
          filename: file.name,
          mimeType: type,
          stream: file.openRead(),
          length: length,
        ),
        isMediaUpload: true,
      );
    } catch (_) {
      if (mounted) _notice('Could not open the selected attachment.');
    } finally {
      if (mounted) setState(() => _pickingMedia = false);
    }
  }

  Future<void> _openMedia(String url) async {
    try {
      if (await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (_) {
      // The link may no longer be available.
    }
    if (mounted) _notice('Could not open this link.');
  }

  void _openChatPhoto(String url) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          backgroundColor: Colors.white,
          body: SafeArea(
            child: Stack(
              fit: StackFit.expand,
              children: [
                InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: Image.network(
                    url,
                    fit: BoxFit.contain,
                    semanticLabel: 'Chat photo',
                    loadingBuilder: (_, image, progress) => progress == null
                        ? image
                        : const Center(child: CircularProgressIndicator()),
                    errorBuilder: (_, _, _) =>
                        const Center(child: Text('Could not load this photo.')),
                  ),
                ),
                PositionedDirectional(
                  start: 12,
                  top: 8,
                  child: IconButton.filled(
                    tooltip: 'Close photo',
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0x99000000),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _timeLabel(Object? value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (parsed == null) return '';
    final hour = parsed.hour % 12 == 0 ? 12 : parsed.hour % 12;
    final minute = parsed.minute.toString().padLeft(2, '0');
    return '$hour:$minute ${parsed.hour >= 12 ? 'PM' : 'AM'}';
  }

  String _contentLabel(Object? value) {
    if (value is Map) {
      final links = value['links'];
      if (links is List) return links.map((item) => item.toString()).join('\n');
      return (value['text'] ?? value['caption'] ?? value['message'])
              ?.toString() ??
          '';
    }
    if (value is List) return value.whereType<String>().join('\n');
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
        try {
          return _contentLabel(jsonDecode(trimmed));
        } on FormatException {
          // Keep ordinary text unchanged if it only resembles JSON.
        }
      }
    }
    return value?.toString() ?? '';
  }

  Map<String, dynamic>? _decodeOfferMessage(Map<String, dynamic> item) {
    final raw = item['content'];
    Object? decoded = raw;
    if (raw is String) {
      try {
        decoded = jsonDecode(raw);
      } on FormatException {
        return null;
      }
    }
    if (decoded is! Map) return null;
    return {
      ...Map<String, dynamic>.from(decoded),
      'made_by_role': decoded['role'] ?? item['sender_role'],
      'offer_status': 'superseded',
      'created_at': item['created_at'],
    };
  }

  bool _sameOfferAmount(Object? first, Object? second) {
    final firstAmount = num.tryParse(first?.toString() ?? '');
    final secondAmount = num.tryParse(second?.toString() ?? '');
    return firstAmount != null && secondAmount != null
        ? firstAmount == secondAmount
        : first?.toString() == second?.toString();
  }

  String _dealStatusLabel(Object? value) {
    final status = value?.toString().toLowerCase() ?? '';
    switch (status) {
      case 'negotiating':
        return 'Waiting';
      case 'accepted':
        return 'Accepted';
      case 'payment_pending':
        return 'Payment pending';
      case 'payment_secured':
        return 'Payment secured';
      case 'video_submitted':
      case 'link_submitted':
        return 'In progress';
      case 'completed':
        return 'Completed';
      case 'rejected':
        return 'Rejected';
      default:
        return status.isEmpty ? '—' : status.replaceAll('_', ' ');
    }
  }

  Iterable<String?> _partnerPhotos(Map deal) sync* {
    final campaign = _detail?['campaign'];
    if (widget.isCreator) {
      yield* ChatAvatar.brandPhotos(deal);
      if (campaign is Map) yield* ChatAvatar.brandPhotos(campaign);
      yield* widget.brandPhotos;
      yield* ChatAvatar.brandProfilePhotos(_partnerProfile);
      return;
    }
    yield* ChatAvatar.creatorPhotos(_partnerProfile);
    yield* ChatAvatar.dealCreatorPhotos(deal);
  }

  String? _partnerImage(Map deal) =>
      _partnerPhotos(deal).whereType<String>().firstOrNull;

  Widget _conversationHeader(String partner, Map<String, dynamic> deal) {
    return Container(
      height: 58,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFF3F4F6))),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Get.back(),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 32, height: 40),
            icon: const AppBackIcon(),
          ),
          const SizedBox(width: 8),
          ChatAvatar(label: partner, photos: _partnerPhotos(deal), size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              partner,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1E1A34),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _campaignOfferCard(Map<String, dynamic> deal) {
    final amount =
        deal['budget_per_influencer'] ??
        deal['campaign_budget'] ??
        deal['agreed_amount'];
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        width: 236,
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF3EAFE),
          border: Border.all(color: const Color(0xFFE6D7FA)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: const Text(
                'Campaign Offer',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF241B35),
                ),
              ),
            ),
            const Divider(height: 1, color: Color(0xFFD9C7EF)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      amount == null ? 'Offer: —' : 'Offer: ₹$amount',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        color: Color(0xFF262233),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    constraints: const BoxConstraints(maxWidth: 110),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFA77BEF),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      _dealStatusLabel(deal['deal_status']),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 9,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _offerMessageCard(Map<String, dynamic> offer) {
    final isMine =
        offer['made_by_role']?.toString() ==
        (widget.isCreator ? 'creator' : 'brand');
    final status = offer['offer_status']?.toString().toLowerCase() ?? '';
    final canRespond = status == 'pending' && !isMine && !_chatLocked;
    final dealId = widget.dealId;
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        width: (MediaQuery.sizeOf(context).width * .75).clamp(0, 290),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isMine ? const Color(0xFFF0E5FB) : Colors.white,
          border: Border.all(color: const Color(0xFFE6D7FA)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isMine
                  ? 'Your Offer'
                  : (widget.isCreator ? 'Brand Offer' : 'Influencer Offer'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Divider(height: 12, color: Color(0xFFD9C7EF)),
            const Text(
              'Your Offer Amount',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                color: Color(0xFF454052),
              ),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
              decoration: BoxDecoration(
                color: isMine ? const Color(0xFFA77BEF) : Colors.white,
                border: Border.all(color: const Color(0xFFE1DAE9)),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                '₹ ${offer['amount'] ?? offer['offer_amount'] ?? '—'}',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: isMine ? Colors.white : Colors.black87,
                ),
              ),
            ),
            if ((offer['message']?.toString().trim().isNotEmpty ?? false)) ...[
              const SizedBox(height: 7),
              const Text(
                'Message',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  color: Color(0xFF454052),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  offer['message'].toString(),
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    color: Color(0xFF2F2B37),
                  ),
                ),
              ),
            ],
            if (canRespond) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _sending ? null : () => _offer(counter: true),
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 29),
                        side: const BorderSide(color: Color(0xFFD4C8E7)),
                        foregroundColor: const Color(0xFF4A4255),
                      ),
                      child: const Text(
                        'Negotiate',
                        style: TextStyle(fontSize: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: FilledButton(
                      onPressed: _sending
                          ? null
                          : () => _run(
                              () => CollaborationApi.acceptOffer(dealId),
                            ),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFA77BEF),
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 29),
                      ),
                      child: const Text(
                        'Accept',
                        style: TextStyle(fontSize: 10),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                _timeLabel(offer['created_at']),
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 10,
                  color: Color(0xFF8A8491),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _messageBubble(Map<String, dynamic> item) {
    final type = item['message_type']?.toString().toLowerCase() ?? 'text';
    final mine =
        item['sender_role']?.toString() ==
        (widget.isCreator ? 'creator' : 'brand');
    if (const {
      'image',
      'photo',
      'video',
      'audio',
      'media',
      'attachment',
    }.contains(type)) {
      return _mediaBubble(item, mine, type);
    }
    final text = _contentLabel(item['content']);
    final time = _timeLabel(item['created_at']);
    if (type == 'system' || type == 'payment') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F2FA),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: Color(0xFF6F687A)),
            ),
          ),
        ),
      );
    }
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * .76,
        ),
        margin: const EdgeInsets.only(bottom: 9),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: mine ? const Color(0xFFF1EAFF) : Colors.white,
          border: mine ? null : Border.all(color: const Color(0xFFE5E7EB)),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(14),
            topRight: const Radius.circular(14),
            bottomLeft: Radius.circular(mine ? 14 : 4),
            bottomRight: Radius.circular(mine ? 4 : 14),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              text,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12.5,
                height: 1.35,
                color: Color(0xFF1E1A34),
              ),
            ),
            if (time.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                time,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 9.5,
                  color: Color(0xFF888888),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _mediaBubble(Map<String, dynamic> item, bool mine, String type) {
    Object? content = item['content'];
    if (content is String && content.trimLeft().startsWith('{')) {
      try {
        content = jsonDecode(content);
      } on FormatException {
        content = null;
      }
    }
    final media = content is Map ? content : const <String, dynamic>{};
    final url = HomeApi.mediaUrl(
      item['media_url'] ??
          item['file_url'] ??
          item['image_url'] ??
          item['video_url'] ??
          item['audio_url'] ??
          media['media_url'] ??
          media['url'] ??
          media['file_url'] ??
          media['image_url'] ??
          media['video_url'] ??
          media['audio_url'] ??
          media['file_path'] ??
          media['video_path'] ??
          media['audio_path'] ??
          media['image_path'] ??
          (content is String ? content : null),
    );
    final path = url == null ? '' : Uri.parse(url).path.toLowerCase();
    final mimeType =
        (media['mime_type'] ?? item['mime_type'])?.toString() ??
        _attachmentTypes[path.split('.').last];
    final audio = type == 'audio' || (mimeType?.startsWith('audio/') ?? false);
    final video = type == 'video' || (mimeType?.startsWith('video/') ?? false);
    final caption = (media['caption'] ?? item['caption'])?.toString();
    final thumbnail = HomeApi.mediaUrl(
      media['thumbnail_url'] ?? item['thumbnail_url'],
    );
    final photo = audio || video ? null : HomeApi.mediaImageUrl(url);
    final preview = video ? thumbnail : photo;
    final placeholder = ColoredBox(
      color: const Color(0xFFF1E7FD),
      child: Center(
        child: Icon(
          audio
              ? Icons.audiotrack_outlined
              : video
              ? Icons.play_circle_outline
              : Icons.image_outlined,
          size: 38,
          semanticLabel: video ? 'Play chat video' : null,
        ),
      ),
    );
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            InkWell(
              onTap: photo != null
                  ? () => _openChatPhoto(photo)
                  : url == null
                  ? null
                  : video
                  ? () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => ChatVideoScreen(url: url),
                      ),
                    )
                  : () => _openMedia(url),
              child: audio
                  ? Container(
                      width: 142,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1E7FD),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.play_circle_outline),
                          SizedBox(width: 8),
                          Text('Audio'),
                        ],
                      ),
                    )
                  : _mediaPreview(preview, placeholder, video),
            ),
            if (caption != null && caption.isNotEmpty)
              SizedBox(
                width: 142,
                child: Text(caption, style: const TextStyle(fontSize: 13)),
              ),
            Text(
              _timeLabel(item['created_at']),
              style: const TextStyle(fontSize: 10, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mediaPreview(String? preview, Widget placeholder, bool video) =>
      ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 142,
          height: 180,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (preview == null)
                placeholder
              else
                Image.network(
                  preview,
                  fit: BoxFit.cover,
                  semanticLabel: video
                      ? 'Video preview'
                      : 'Chat photo thumbnail',
                  errorBuilder: (_, _, _) => placeholder,
                ),
              if (video && preview != null)
                const Center(
                  child: Icon(
                    Icons.play_circle_fill,
                    color: Colors.white,
                    size: 36,
                    semanticLabel: 'Play chat video',
                  ),
                ),
            ],
          ),
        ),
      );

  Widget _paymentCard(
    Map<String, dynamic>? payment,
    Map<String, dynamic> deal,
  ) {
    final dealStatus = deal['deal_status']?.toString().toLowerCase();
    final paymentStatus = payment?['payment_status']?.toString().toLowerCase();
    final secured =
        const {
          'payment_secured',
          'video_submitted',
          'link_submitted',
          'completed',
        }.contains(dealStatus) ||
        const {'secured', 'payment_secured'}.contains(paymentStatus);
    final pending =
        !secured &&
        (dealStatus == 'payment_pending' || paymentStatus == 'pending');
    final canPay =
        !_chatLocked &&
        !widget.isCreator &&
        !secured &&
        !pending &&
        dealStatus == 'accepted';
    if (payment == null && !pending && !secured && dealStatus != 'accepted') {
      return const SizedBox.shrink();
    }
    final amount = _asNumber(deal['agreed_amount'] ?? payment?['amount']);
    return _workflowCard('Payment', [
      Text(
        amount == null ? '—' : _payoutMoney(amount),
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 12),
      if (canPay)
        _chatButton('Proceed to Pay', _sending ? null : _createPaymentOrder)
      else
        Text(
          secured
              ? 'Payment Secured'
              : pending
              ? 'Payment pending'
              : 'Awaiting payment',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: secured ? const Color(0xFF327F58) : const Color(0xFF7950C9),
          ),
        ),
    ], highlighted: secured);
  }

  Widget _chatButton(String label, VoidCallback? onPressed) => FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: const Color(0xFFA77BEF),
      foregroundColor: Colors.white,
      shape: const StadiumBorder(),
    ),
    onPressed: onPressed,
    child: Text(label),
  );

  Widget _workflowCard(
    String title,
    List<Widget> content, {
    bool highlighted = false,
  }) {
    return Align(
      alignment: highlighted ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .75,
        ),
        child: Container(
          width: 290,
          margin: const EdgeInsets.only(top: 8, bottom: 10),
          decoration: BoxDecoration(
            color: highlighted ? const Color(0xFFF0E5FB) : Colors.white,
            border: Border.all(color: const Color(0xFFE1DAE9)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(children: content),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showAttachmentMenu(BuildContext anchorContext) async {
    final brand = !widget.isCreator;
    final anchor = anchorContext.findRenderObject()! as RenderBox;
    final overlay =
        Overlay.of(anchorContext).context.findRenderObject()! as RenderBox;
    final origin = anchor.localToGlobal(
      brand ? const Offset(-8, -95) : const Offset(0, -123),
      ancestor: overlay,
    );
    setState(() => _attachmentMenuOpen = true);
    final selection = await showMenu<_ChatAttachment>(
      context: anchorContext,
      position: RelativeRect.fromSize(origin & anchor.size, overlay.size),
      constraints: const BoxConstraints.tightFor(width: 164),
      menuPadding: EdgeInsets.zero,
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xCCBB93FF)),
      ),
      items: [
        _attachmentOption(
          _ChatAttachment.camera,
          'Camera',
          Icons.camera_alt_rounded,
        ),
        _attachmentOption(
          _ChatAttachment.gallery,
          'Gallery',
          Icons.image_rounded,
        ),
        if (!brand)
          _attachmentOption(
            _ChatAttachment.submitLink,
            'Submit Link',
            Icons.link,
          ),
      ],
    );
    if (!mounted) return;
    setState(() => _attachmentMenuOpen = false);
    if (selection != null) await _handleAttachment(selection);
  }

  Widget _attachmentMenu({required bool brand}) => Builder(
    builder: (anchorContext) => InkWell(
      customBorder: const CircleBorder(),
      onTap: _sending || _pickingMedia || _attachmentMenuOpen
          ? null
          : () => _showAttachmentMenu(anchorContext),
      child: Tooltip(
        message: _attachmentMenuOpen
            ? 'Close attachment menu'
            : 'Add attachment',
        child: brand || _attachmentMenuOpen
            ? SizedBox(
                width: 42,
                height: 42,
                child: Icon(
                  _attachmentMenuOpen ? Icons.close : Icons.add,
                  color: brand ? const Color(0xFF717171) : Colors.black,
                  size: 20,
                ),
              )
            : const CircleAvatar(
                radius: 21,
                backgroundColor: Color(0xFFB18CFF),
                child: Icon(Icons.add, color: Colors.white, size: 26),
              ),
      ),
    ),
  );

  PopupMenuItem<_ChatAttachment> _attachmentOption(
    _ChatAttachment source,
    String label,
    IconData icon,
  ) => PopupMenuItem(
    value: source,
    height: widget.isCreator ? 37 : 42.5,
    child: Row(
      children: [
        Icon(icon, size: 19, color: const Color(0xFFB18CFF)),
        const SizedBox(width: 12),
        Text(label, style: const TextStyle(fontSize: 14, color: Colors.black)),
      ],
    ),
  );

  Widget _composer() {
    final brand = !widget.isCreator;
    final attachmentInside = brand || _attachmentMenuOpen;
    final attachment = _attachmentMenu(brand: brand);
    return SafeArea(
      top: false,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: brand ? 16 : 14, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          border: brand
              ? null
              : const Border(top: BorderSide(color: Color(0xFFF3F4F6))),
        ),
        child: Row(
          children: [
            if (!attachmentInside) ...[attachment, const SizedBox(width: 10)],
            Expanded(
              child: Container(
                height: attachmentInside ? 52 : 44,
                padding: EdgeInsets.symmetric(
                  horizontal: attachmentInside ? 8 : 14,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(
                    color: attachmentInside
                        ? const Color(0xCCBB93FF)
                        : const Color(0xFFE5E7EB),
                    width: attachmentInside ? 1 : 1.2,
                  ),
                  borderRadius: BorderRadius.circular(
                    attachmentInside ? 14 : 22,
                  ),
                ),
                child: Row(
                  children: [
                    if (attachmentInside) attachment,
                    Expanded(
                      child: TextField(
                        controller: _message,
                        enabled: !_sending,
                        onSubmitted: (_) => _send(),
                        textInputAction: TextInputAction.send,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 13,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Type a message',
                          hintStyle: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            color: Color(0xFF9CA3AF),
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Send message',
                      onPressed: _sending ? null : _send,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: 30,
                        height: 36,
                      ),
                      icon: Icon(
                        Icons.send_outlined,
                        size: brand ? 23 : 20,
                        color: brand
                            ? const Color(0xFF555555)
                            : const Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    final deal = detail?['deal'] is Map
        ? Map<String, dynamic>.from(detail!['deal'])
        : const <String, dynamic>{};
    final offer = detail?['latest_offer'] is Map
        ? Map<String, dynamic>.from(detail!['latest_offer'])
        : null;
    final submission = detail?['submission'] is Map
        ? Map<String, dynamic>.from(detail!['submission'])
        : null;
    final payment = detail?['payment'] is Map
        ? Map<String, dynamic>.from(detail!['payment'])
        : null;
    final partner = widget.isCreator
        ? deal['brand_name']?.toString() ?? 'Brand'
        : deal['creator_name']?.toString() ?? 'Creator';
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Column(
          children: [
            _conversationHeader(partner, deal),
            if (_loading)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              Expanded(
                child: _StateCard(message: _error!, onRetry: _load),
              )
            else ...[
              Expanded(
                child: ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                  children: [
                    _campaignOfferCard(deal),
                    ..._conversationTimeline(offer),
                    _paymentCard(payment, deal),
                    if (submission != null) _submissionCard(submission, deal),
                    if (!_chatLocked) ..._workflowActions(deal, offer),
                    if (widget.isCreator && !_chatLocked && _showFinalLinkForm)
                      Align(
                        key: const ValueKey('final-link-form'),
                        alignment: Alignment.centerRight,
                        child: SizedBox(
                          width: MediaQuery.sizeOf(context).width * .76,
                          child: SubmitFinalLinkForm(
                            busy: _sending,
                            onSubmit: _submitLinks,
                            onCancel: () =>
                                setState(() => _showFinalLinkForm = false),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (_uploadingMedia)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 8),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          'Sending attachment…',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              if (_chatLocked)
                const Padding(
                  padding: EdgeInsets.all(18),
                  child: Text(
                    'This chat is locked. Messaging is no longer available.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Color(0xFF77717C)),
                  ),
                )
              else
                _composer(),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _conversationTimeline(Map<String, dynamic>? offer) {
    final entries = <Map<String, dynamic>>[];
    for (final message in _messages) {
      if (message['message_type']?.toString().toLowerCase() == 'offer') {
        final historicalOffer = _decodeOfferMessage(message);
        if (historicalOffer == null) {
          entries.add({...message, 'content': 'Offer details unavailable.'});
          continue;
        }
        final duplicatesLatest =
            offer != null && _sameOfferEvent(historicalOffer, offer);
        if (!duplicatesLatest) {
          entries.add({'_timeline_type': 'offer', ...historicalOffer});
        }
        continue;
      }
      entries.add(message);
    }
    if (offer != null) entries.add({'_timeline_type': 'offer', ...offer});
    entries.sort((a, b) {
      final aTime =
          DateTime.tryParse(a['created_at']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final bTime =
          DateTime.tryParse(b['created_at']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      return aTime.compareTo(bTime);
    });
    if (entries.isEmpty) {
      return [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 18),
          child: Text(
            'No messages yet.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11,
              color: Color(0xFF89838F),
            ),
          ),
        ),
      ];
    }
    return entries.map((entry) {
      if (entry['_timeline_type'] == 'offer') return _offerMessageCard(entry);
      return _messageBubble(entry);
    }).toList();
  }

  bool _sameOfferEvent(
    Map<String, dynamic> historicalOffer,
    Map<String, dynamic> latestOffer,
  ) {
    if (historicalOffer['made_by_role']?.toString() !=
            latestOffer['made_by_role']?.toString() ||
        !_sameOfferAmount(
          historicalOffer['amount'],
          latestOffer['amount'] ?? latestOffer['offer_amount'],
        )) {
      return false;
    }
    final historicalTime = DateTime.tryParse(
      historicalOffer['created_at']?.toString() ?? '',
    );
    final latestTime = DateTime.tryParse(
      latestOffer['created_at']?.toString() ?? '',
    );
    if (historicalTime == null || latestTime == null) return true;
    return historicalTime.difference(latestTime).abs() <=
        const Duration(seconds: 5);
  }

  List<Widget> _workflowActions(
    Map<String, dynamic> deal,
    Map<String, dynamic>? offer,
  ) {
    final isNegotiating = deal['deal_status']?.toString() == 'negotiating';
    final actions = <Widget>[];
    if (isNegotiating && offer == null) {
      actions.add(
        OutlinedButton(
          onPressed: _sending ? null : _offer,
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF8F63D8),
            side: const BorderSide(color: Color(0xFFD8C4F3)),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
            minimumSize: const Size(0, 32),
            textStyle: const TextStyle(fontFamily: 'Poppins', fontSize: 11),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          child: const Text('Make an offer'),
        ),
      );
    }
    if (actions.isEmpty) return const [];
    return [
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Wrap(spacing: 8, runSpacing: 4, children: actions),
        ),
      ),
    ];
  }

  Widget _submissionCard(
    Map<String, dynamic> submission,
    Map<String, dynamic> deal,
  ) {
    Object? links = submission['instagram_links'];
    if (links is String && links.trimLeft().startsWith('[')) {
      try {
        links = jsonDecode(links);
      } on FormatException {
        links = null;
      }
    }
    final candidates = [
      if (links is List)
        ...links
      else if (links is String)
        ...links.split(RegExp(r'[\s,]+')),
      if (submission['video_path'] != null) submission['video_path'],
    ];
    final urls = <String>[];
    for (final value in candidates) {
      if (value is! String || value.trim().isEmpty) continue;
      final url = HomeApi.mediaUrl(value);
      if (url != null) urls.add(url);
    }
    if (urls.isEmpty) return const SizedBox.shrink();
    final canReview =
        !widget.isCreator &&
        !_chatLocked &&
        const {
          'video_submitted',
          'link_submitted',
        }.contains(deal['deal_status']);
    return _workflowCard('Request Submit', [
      for (final url in urls)
        Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.only(left: 10),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFE1DAE9)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  url,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF5740B4),
                  ),
                ),
              ),
              TextButton(
                onPressed: () => _openMedia(url),
                child: const Text('Open'),
              ),
            ],
          ),
        ),
      if (canReview)
        Wrap(
          spacing: 10,
          alignment: WrapAlignment.center,
          children: [
            OutlinedButton(
              onPressed: _sending ? null : _disapprove,
              child: const Text('Disapprove'),
            ),
            _chatButton(
              'Approve',
              _sending
                  ? null
                  : () => _run(
                      () => CollaborationApi.approveLinks(widget.dealId),
                    ),
            ),
          ],
        ),
    ], highlighted: widget.isCreator);
  }
}

class _StateCard extends StatelessWidget {
  const _StateCard({required this.message, this.onRetry});
  final String message;
  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    ),
  );
}
