import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:snaapii/widgets/app_back_icon.dart';

import '../../services/auth_api.dart';
import '../../services/collaboration_api.dart';
import '../../services/home_api.dart';
import '../../widgets/creator_widget/otp_bottom_sheet_content.dart';
import '../../widgets/custom_button.dart';

class DealAgreementScreen extends StatefulWidget {
  const DealAgreementScreen({
    super.key,
    required this.dealId,
    required this.isCreator,
    this.partnerImage,
    this.campaignDescription,
    required this.initialAgreement,
  });
  final int dealId;
  final bool isCreator;
  final String? partnerImage;
  final String? campaignDescription;
  final Map<String, dynamic> initialAgreement;

  @override
  State<DealAgreementScreen> createState() => _DealAgreementScreenState();
}

class _DealAgreementScreenState extends State<DealAgreementScreen> {
  late Future<Map<String, dynamic>> _agreement;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _agreement = Future.value(widget.initialAgreement);
  }

  void _notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _accept(Map<String, dynamic> agreement) async {
    if (_busy || !_canRespond(agreement)) return;
    setState(() => _busy = true);
    try {
      final mobile = await CollaborationApi.sendAgreementOtp(widget.dealId);
      if (!mounted) return;
      var fullyAgreed = false;
      final verified = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        isDismissible: false,
        enableDrag: false,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) => OtpBottomSheetContent(
          mobileNumber: mobile,
          onResendCode: () => CollaborationApi.sendAgreementOtp(widget.dealId),
          onVerifyCode: (code) async {
            final result = await CollaborationApi.verifyAgreementOtp(
              widget.dealId,
              code,
            );
            final resultDealId = _value(result['deal_id']);
            final confirmed =
                (resultDealId == null || resultDealId == '${widget.dealId}'
                    ? _confirmedAcceptance(result)
                    : null) ??
                _confirmedAcceptance(
                  await CollaborationApi.agreement(widget.dealId),
                );
            if (confirmed == null) {
              throw const ApiException(
                'Acceptance has not been confirmed yet. Reopen the agreement to check its status.',
              );
            }
            fullyAgreed = confirmed;
          },
          onVerified: () => Navigator.pop(sheetContext, true),
        ),
      );
      if (verified != true || !mounted) return;
      await _showAccepted(fullyAgreed);
      if (mounted && widget.isCreator) await _showReminder(agreement);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (error) {
      _notice(error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showAccepted(bool fullyAgreed) => showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(
              radius: 40,
              backgroundColor: Color(0xFF22C55E),
              child: Icon(Icons.check_rounded, color: Colors.white, size: 52),
            ),
            const SizedBox(height: 18),
            const Text(
              'Accepted',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Text(
              fullyAgreed
                  ? 'You have successfully accepted the agreement. You can continue to chat.'
                  : 'Your acceptance has been recorded. You can return to chat.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
            ),
            const SizedBox(height: 20),
            CustomButton(
              text: 'Close',
              width: double.infinity,
              height: 44,
              fontSize: 14,
              borderColor: const Color(0xFFC4B5FD),
              textColor: const Color(0xFF8655FE),
              onTap: () => Navigator.pop(dialogContext),
            ),
          ],
        ),
      ),
    ),
  );

  Future<void> _showReminder(Map<String, dynamic> agreement) {
    final deliverables = _deliverables(agreement);
    final description = _value(
      agreement['campaign_description'] ??
          agreement['description'] ??
          widget.campaignDescription,
    );
    final about = description ?? _value(agreement['campaign_name']);
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Reminder Note',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const Divider(height: 26, color: _border),
              if (deliverables.isNotEmpty) ...[
                const Text('Deliverable', style: _bold),
                const SizedBox(height: 8),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFFEDE8FF),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        for (final (index, entry) in deliverables.indexed) ...[
                          if (index > 0)
                            const VerticalDivider(
                              width: 1,
                              indent: 8,
                              endIndent: 8,
                              color: Color(0xFFC4B5FD),
                            ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(entry.icon, size: 20, color: _accent),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${entry.label} ${entry.count}',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: _accent,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              if (about != null) ...[
                const Text('About Campaign', style: _bold),
                const SizedBox(height: 6),
                Text(about, style: _body),
                const SizedBox(height: 18),
              ],
              CustomButton(
                text: 'Continue to Chat',
                isGradient: true,
                width: double.infinity,
                textColor: Colors.white,
                height: 48,
                fontSize: 15,
                onTap: () => Navigator.pop(dialogContext),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _decline() async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Decline agreement?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Decline'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      await CollaborationApi.declineAgreement(widget.dealId);
      if (mounted) Navigator.pop(context, false);
    } on ApiException catch (error) {
      _notice(error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static const _accent = Color(0xFF8655FE);
  static const _border = Color(0xFFE5E7EB);
  static const _body = TextStyle(
    fontSize: 12,
    height: 1.4,
    color: Color(0xFF1E1A34),
  );
  static const _bold = TextStyle(
    color: Color(0xFF1E1A34),
    fontWeight: FontWeight.w700,
  );
  static const _deliverableTypes = [
    ('reels', 'Reel', Icons.smart_display_outlined),
    ('stories', 'Story', Icons.play_circle_outline_rounded),
    ('posts', 'Post', Icons.photo_camera_outlined),
  ];

  static String? _value(Object? value) {
    final text = value?.toString().trim();
    return text == null || text.isEmpty ? null : text;
  }

  static bool _isAgreed(Object? value) =>
      CollaborationApi.agreementFlag(value) == true;

  // Null means the backend has provided no proof of acceptance for this role.
  bool? _confirmedAcceptance(Map<String, dynamic> data) {
    final statuses = [
      for (final field in ['agreement_status', 'status', 'deal_status'])
        _value(data[field])?.toLowerCase(),
    ];
    if (statuses.any(
      const {'declined', 'rejected', 'cancelled', 'canceled'}.contains,
    )) {
      return null;
    }
    final other = data[widget.isCreator ? 'brand_agreed' : 'creator_agreed'];
    final signed = CollaborationApi.agreementSigned(
      data,
      isCreator: widget.isCreator,
    );
    if (signed == true) {
      return _isAgreed(other) || statuses.contains('agreed');
    }
    if (signed == null && statuses.contains('agreed')) {
      return other == null || _isAgreed(other);
    }
    return null;
  }

  List<({String label, int count, IconData icon})> _deliverables(
    Map<String, dynamic> data,
  ) => [
    for (final (field, label, icon) in _deliverableTypes)
      if (int.tryParse('${data[field]}') case final count? when count > 0)
        (label: label, count: count, icon: icon),
  ];

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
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
            child: FutureBuilder<Map<String, dynamic>>(
              future: _agreement,
              builder: (context, snapshot) {
                final data = snapshot.data;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _partnerHeader(data),
                    if (snapshot.connectionState != ConnectionState.done)
                      const Expanded(
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (data == null)
                      Expanded(
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                snapshot.error?.toString() ??
                                    'Agreement unavailable.',
                                textAlign: TextAlign.center,
                              ),
                              TextButton(
                                onPressed: () => setState(
                                  () => _agreement = CollaborationApi.agreement(
                                    widget.dealId,
                                  ),
                                ),
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else ...[
                      Expanded(child: _agreementPage(data)),
                      if (_canRespond(data)) _actions(data),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );

  Widget _partnerHeader(Map<String, dynamic>? data) {
    final name = _value(
      data?[widget.isCreator ? 'brand_name' : 'creator_name'],
    );
    final image =
        widget.partnerImage ??
        HomeApi.mediaUrl(
          data?[widget.isCreator
              ? 'brand_logo'
              : 'creator_profile_picture_url'],
        );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: _border)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            onPressed: _busy ? null : () => Navigator.maybePop(context),
            icon: const AppBackIcon(),
          ),
          if (name != null) ...[
            CircleAvatar(
              radius: 23,
              backgroundColor: const Color(0xFFE8DDFC),
              foregroundImage: image == null ? null : NetworkImage(image),
              onForegroundImageError: image == null ? null : (_, _) {},
              child: Text(
                name.characters.first.toUpperCase(),
                style: const TextStyle(
                  color: _accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(
              name ?? 'Agreement',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  bool _canRespond(Map<String, dynamic> data) =>
      CollaborationApi.agreementSigned(data, isCreator: widget.isCreator) !=
          true &&
      !CollaborationApi.agreementClosed(data);

  Widget _agreementPage(Map<String, dynamic> data) {
    final rawDate = _value(data['effective_date']);
    final date = DateTime.tryParse(rawDate ?? '');
    final effectiveDate = date == null
        ? rawDate
        : MaterialLocalizations.of(context).formatShortDate(date);
    final terms = _value(data['terms'] ?? data['agreement_text']);
    final payment = _value(data['total_payment']);
    final handle = _value(
      data['creator_instagram_handle'] ?? data['creator_handle'],
    );
    final address = _value(data['registered_address'] ?? data['brand_address']);
    final deliverables = _deliverables(data);
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
      children: [
        _buildHeaderBanner(),
        const SizedBox(height: 12),
        _card(
          _columns(
            _metadata('Agreement ID', _value(data['deal_code'])),
            _metadata('Effective Date', effectiveDate),
          ),
        ),
        _section('PARTIES TO THE AGREEMENT', [
          const Text(
            'This Collaboration Agreement is entered into between the following parties.',
            textAlign: TextAlign.center,
            style: _body,
          ),
          const SizedBox(height: 10),
          _columns(
            _party('Creator Details', {
              'Full Name': _value(data['creator_name']),
              'Instagram Handle': handle,
            }),
            _party('Brand / Agency Details', {
              'Brand Name': _value(data['brand_name']),
              'Registered Address': address,
            }),
          ),
        ]),
        _section('CAMPAIGN DETAILS', [
          if (_value(data['campaign_name']) case final name?)
            _line('Campaign Name', name),
        ]),
        if (deliverables.isNotEmpty)
          _section('SCOPE OF WORK & DELIVERABLES', [
            const Text('Deliverables', style: _bold),
            for (final entry in deliverables)
              Text(
                '• ${entry.count} Instagram ${entry.label}${entry.count == 1 ? '' : 's'}',
                style: _body,
              ),
          ]),
        if (payment != null)
          _section('COMPENSATION & PAYMENT TERMS', [
            _line('Total Payment', '₹ $payment'),
          ]),
        if (terms != null)
          _section('AGREEMENT TERMS', [Text(terms, style: _body)]),
        if (data['brand_agreed'] != null || data['creator_agreed'] != null)
          _section('ACCEPTANCE & CONFIRMATION', [
            if (data['brand_agreed'] != null)
              _line(
                'Brand Acceptance',
                _isAgreed(data['brand_agreed']) ? 'Accepted' : 'Pending',
              ),
            if (data['creator_agreed'] != null)
              _line(
                'Creator Acceptance',
                _isAgreed(data['creator_agreed']) ? 'Accepted' : 'Pending',
              ),
          ]),
      ],
    );
  }

  Widget _metadata(String label, String? value) => Column(
    children: [
      Text(label, textAlign: TextAlign.center, style: _body),
      const SizedBox(height: 2),
      Text(value ?? '—', textAlign: TextAlign.center, style: _bold),
    ],
  );

  Widget _columns(Widget left, Widget right) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: left),
        const VerticalDivider(width: 18, color: _border),
        Expanded(child: right),
      ],
    ),
  );

  Widget _party(String heading, Map<String, String?> fields) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        heading,
        textAlign: TextAlign.center,
        style: _bold.copyWith(fontSize: 12),
      ),
      const SizedBox(height: 6),
      for (final entry in fields.entries)
        if (entry.value case final value?) _line(entry.key, value),
    ],
  );

  Widget _line(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 3),
    child: Text.rich(
      TextSpan(
        style: _body,
        children: [
          TextSpan(
            text: '$label: ',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          TextSpan(text: value),
        ],
      ),
    ),
  );

  Widget _section(String title, List<Widget> children) => _card(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: _bold.copyWith(fontSize: 12.5, letterSpacing: .4),
        ),
        const SizedBox(height: 8),
        ...children,
      ],
    ),
  );

  Widget _card(Widget child) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      border: Border.all(color: _border),
      borderRadius: BorderRadius.circular(10),
    ),
    child: child,
  );

  Widget _actions(Map<String, dynamic> data) => Container(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: _border)),
    ),
    padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
    child: Row(
      children: [
        Expanded(
          flex: 4,
          child: CustomButton(
            text: 'Decline',
            fontSize: 14,
            textColor: Colors.black,
            borderColor: const Color(0xFFD6C8FF),
            onTap: _decline,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 6,
          child: CustomButton(
            text: _busy ? 'Please wait…' : 'Accept Agreement',
            isGradient: true,
            fontSize: 14,
            textColor: Colors.white,
            onTap: () => _accept(data),
          ),
        ),
      ],
    ),
  );

  Widget _buildHeaderBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 14.0),
      decoration: BoxDecoration(
        color: const Color(0xFFA475EE),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF9E8EFE).withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.assignment_outlined,
              color: Color(0xFF8655FE),
              size: 26,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Collaboration Agreement',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Please review all terms and conditions carefully before accepting',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                    color: Colors.white,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
