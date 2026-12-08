import 'package:flutter/material.dart';
import 'package:snaapii/widgets/app_back_icon.dart';
import '../../services/auth_api.dart';
import '../../services/wallet_api.dart';
import '../../widgets/custom_button.dart';
import 'add_withdrawal_account_screen.dart';

class WithdrawalFlowScreen extends StatefulWidget {
  const WithdrawalFlowScreen({super.key, required this.amount});
  final num amount;

  @override
  State<WithdrawalFlowScreen> createState() => _WithdrawalFlowScreenState();
}

class _WithdrawalFlowScreenState extends State<WithdrawalFlowScreen> {
  List<Map<String, dynamic>> _accounts = [];
  Map<String, dynamic>? _selected;
  bool _loading = true;
  bool _summary = false;
  bool _submitting = false;
  String? _error;
  static const _purple = Color(0xFFA774FF);

  @override
  void initState() {
    super.initState();
    _load();
  }

  int? _id(Map<String, dynamic> account) => int.tryParse(
    (account['id'] ?? account['payout_account_id'] ?? '').toString(),
  );

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final accounts = await WalletApi.payoutAccounts();
      if (!mounted) return;
      setState(() {
        _accounts = accounts;
        _selected = null;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _confirm() async {
    final account = _selected;
    if (_submitting || account == null || _id(account) == null) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final accounts = await WalletApi.payoutAccounts();
      if (!accounts.any((entry) => _id(entry) == _id(account))) {
        if (!mounted) return;
        setState(() {
          _summary = false;
          _selected = null;
          _accounts = accounts;
        });
        throw const ApiException(
          'Please select an available withdrawal account.',
        );
      }
      final result = await WalletApi.withdraw(
        amount: widget.amount,
        payoutAccountId: _id(account)!,
      );
      if (!mounted) return;
      final data = result['data'];
      final withdrawal = data is Map && data['withdrawal'] is Map
          ? data['withdrawal'] as Map
          : data is Map
          ? data
          : const {};
      final status = (withdrawal['status'] ?? result['status'])
          .toString()
          .toLowerCase();
      final processing = status == 'pending' || status == 'processing';
      final failed = status == 'failed' || status == 'fail';
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        isDismissible: false,
        enableDrag: false,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (sheetContext) => PopScope(
          canPop: false,
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(Icons.close, color: Colors.black),
                      tooltip: 'Close',
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: const BoxDecoration(
                      color: Color(0xFFEAF8E5),
                      shape: BoxShape.circle,
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: failed
                            ? Colors.red
                            : processing
                            ? _purple
                            : const Color(0xFF43C51C),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        failed
                            ? Icons.close
                            : processing
                            ? Icons.access_time
                            : Icons.check_rounded,
                        size: 64,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    failed
                        ? 'Withdrawal Failed'
                        : processing
                        ? 'Processing'
                        : 'Request Submitted',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    failed
                        ? (result['message']?.toString() ??
                              'Withdrawal failed.')
                        : 'Your withdrawal request has been received',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.black54),
                  ),
                  const SizedBox(height: 28),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5F0FF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 15,
                          backgroundColor: Color(0xFFE1CCFF),
                          child: Icon(
                            Icons.access_time,
                            color: Color(0xFF894DE8),
                            size: 20,
                          ),
                        ),
                        SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Estimated Time',
                                style: TextStyle(fontSize: 12),
                              ),
                              SizedBox(height: 10),
                              Text(
                                'Usually Instant',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              SizedBox(height: 8),
                              Text(
                                'Up to 3 business days',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  CustomButton(
                    text: 'OK',
                    isGradient: true,
                    textColor: Colors.white,
                    width: double.infinity,
                    onTap: () => Navigator.pop(sheetContext),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
      if (error.message.contains('Request already in progress')) {
        await Future<void>.delayed(const Duration(seconds: 3));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Widget _accountCard(Map<String, dynamic> account, {bool summary = false}) {
    final bank = account['account_type']?.toString().toLowerCase() == 'bank';
    final number = account['bank_account_number']?.toString() ?? '';
    final lastFour = number.length > 4
        ? number.substring(number.length - 4)
        : number;
    final verified =
        account['verification_status']?.toString().toLowerCase() == 'verified';
    final selected = _selected != null && _id(account) == _id(_selected!);
    return InkWell(
      onTap: _submitting
          ? null
          : () => setState(() {
              if (summary) {
                _summary = false;
              } else {
                _selected = account;
              }
            }),
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFCCCCCC)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              bank
                  ? Icons.account_balance
                  : Icons.account_balance_wallet_outlined,
              color: _purple,
              size: 30,
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    bank ? 'Bank Account' : 'UPI ID',
                    style: const TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 6),
                  if (bank && account['bank_name'] != null)
                    Text(account['bank_name'].toString()),
                  Text(
                    bank
                        ? '••••$lastFour'
                        : account['upi_id']?.toString() ?? '',
                  ),
                ],
              ),
            ),
            Column(
              children: [
                if (verified)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDDF4EA),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'Verified',
                      style: TextStyle(color: Color(0xFF2B9065)),
                    ),
                  ),
                const SizedBox(height: 8),
                Icon(
                  summary
                      ? Icons.keyboard_arrow_down
                      : selected
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  color: selected ? _purple : Colors.grey,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _amountRow(String label, String value, {bool finalAmount = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                color: finalAmount ? _purple : Colors.black87,
                fontSize: 14,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                color: finalAmount ? _purple : Colors.black,
                fontSize: 20,
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_submitting && !_summary,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop && !_submitting && _summary) setState(() => _summary = false);
    },
    child: Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed: _submitting
                            ? null
                            : () {
                                if (_summary) {
                                  setState(() => _summary = false);
                                } else {
                                  Navigator.pop(context);
                                }
                              },
                        icon: const AppBackIcon(),
                      ),
                      Text(
                        _summary
                            ? 'Withdrawal Summary'
                            : 'Select Withdraw Method',
                        style: const TextStyle(
                          color: _purple,
                          fontSize: 20,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _summary
                                ? 'Please review your details before proceeding'
                                : 'Choose where you want to receive your payment.',
                            style: const TextStyle(color: Colors.grey),
                          ),
                          const SizedBox(height: 28),
                          if (_loading)
                            const Center(child: CircularProgressIndicator()),
                          if (!_summary) ...[
                            ..._accounts.map(
                              (account) => _accountCard(account),
                            ),
                            TextButton(
                              onPressed: () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        const AddWithdrawalAccountScreen(
                                          returnToWithdrawal: true,
                                        ),
                                  ),
                                );
                                if (mounted) _load();
                              },
                              child: const Text('Add Withdrawal Account'),
                            ),
                          ],
                          if (_summary && _selected != null) ...[
                            _accountCard(_selected!, summary: true),
                            const SizedBox(height: 28),
                            const Text(
                              'Amount Details',
                              style: TextStyle(fontSize: 18),
                            ),
                            const SizedBox(height: 18),
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: const Color(0xFFCCCCCC),
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                children: [
                                  _amountRow(
                                    'Withdrawing amount',
                                    '₹ ${widget.amount}',
                                  ),
                                  _amountRow('Processing fee', '₹ 0'),
                                  const Divider(),
                                  _amountRow(
                                    'Final Amount',
                                    '₹ ${widget.amount}',
                                    finalAmount: true,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF5F0FF),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.verified_user_outlined,
                                    color: _purple,
                                  ),
                                  SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'Withdrawing usually processed within 24 hours. In some cases, it may take up to 3 business days.',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              child: Text(
                                _error!,
                                style: const TextStyle(color: Colors.red),
                              ),
                            ),
                          if (_error != null && !_summary)
                            TextButton(
                              onPressed: _load,
                              child: const Text('Retry'),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Opacity(
                    opacity: _selected == null || _submitting ? 0.5 : 1,
                    child: CustomButton(
                      text: _submitting
                          ? 'Submitting...'
                          : _summary
                          ? 'Confirm Withdrawal'
                          : 'Continue',
                      isGradient: true,
                      textColor: Colors.white,
                      width: double.infinity,
                      onTap: () {
                        if (_selected == null || _submitting) return;
                        if (_summary) {
                          _confirm();
                        } else {
                          setState(() => _summary = true);
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
