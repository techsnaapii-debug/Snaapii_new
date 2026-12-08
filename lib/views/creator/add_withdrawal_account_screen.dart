import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:snaapii/widgets/app_back_icon.dart';
import 'add_bank_account_screen.dart';
import 'add_upi_screen.dart';
import '../../services/auth_api.dart';
import '../../services/wallet_api.dart';

class AddWithdrawalAccountScreen extends StatefulWidget {
  const AddWithdrawalAccountScreen({
    super.key,
    this.returnToWithdrawal = false,
  });
  final bool returnToWithdrawal;

  @override
  State<AddWithdrawalAccountScreen> createState() =>
      _AddWithdrawalAccountScreenState();
}

class _AddWithdrawalAccountScreenState
    extends State<AddWithdrawalAccountScreen> {
  String? _selectedMethod;
  List<Map<String, dynamic>> _accounts = const [];
  bool _isLoadingAccounts = true;
  int? _removingAccountId;

  @override
  void initState() {
    super.initState();
    _loadAccounts();
  }

  Future<void> _loadAccounts() async {
    try {
      final accounts = await WalletApi.payoutAccounts();
      if (mounted) setState(() => _accounts = accounts);
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _isLoadingAccounts = false);
    }
  }

  Future<void> _removeAccount(Map<String, dynamic> account) async {
    final id = int.tryParse(account['id']?.toString() ?? '');
    if (id == null || _removingAccountId != null) return;
    setState(() => _removingAccountId = id);
    try {
      await WalletApi.removePayoutAccount(id);
      if (mounted) {
        setState(
          () => _accounts = _accounts
              .where((item) => item['id'] != account['id'])
              .toList(),
        );
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Withdrawal account removed.')),
        );
      }
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _removingAccountId = null);
    }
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
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SizedBox.expand(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 37),

                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16.0,
                      vertical: 8.0,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        GestureDetector(
                          onTap: () => Get.back(),
                          behavior: HitTestBehavior.opaque,
                          child: const AppBackIcon(),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Add Withdrawal Account',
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

                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 20.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const SizedBox(height: 40),

                          Image.asset(
                            'assets/images/withdrawal_icon.png',
                            width: 100,
                            height: 90,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) =>
                                Container(
                                  width: 100,
                                  height: 90,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFB18CFF),
                                    borderRadius: BorderRadius.circular(22),
                                  ),
                                  child: const Center(
                                    child: Icon(
                                      Icons.account_balance_wallet_rounded,
                                      size: 52,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                          ),

                          const SizedBox(height: 24),

                          const Text(
                            'Add Withdrawal Account',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 20,
                              fontWeight: FontWeight.w500,
                              color: Colors.black,
                            ),
                          ),
                          const SizedBox(height: 8),

                          const Text(
                            'Choose where you want to receive your payment.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 12,
                              color: Color(0xFF888888),
                            ),
                          ),

                          const SizedBox(height: 70),

                          _buildOptionCard(
                            id: 'bank',
                            title: 'Bank Account',
                            icon: const Icon(
                              Icons.account_balance_outlined,
                              color: Color(0xFF6B4EFF),
                              size: 26,
                            ),
                          ),

                          const SizedBox(height: 14),

                          _buildOptionCard(
                            id: 'upi',
                            title: 'UPI ID',
                            icon: Image.asset(
                              'assets/images/upi_icon.png',
                              width: 26,
                              height: 26,
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) =>
                                  const Text(
                                    'UPI',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      fontStyle: FontStyle.italic,
                                      color: Color(0xFF6B4EFF),
                                    ),
                                  ),
                            ),
                          ),

                          if (_isLoadingAccounts) ...[
                            const SizedBox(height: 24),
                            const CircularProgressIndicator(),
                          ] else if (_accounts.isNotEmpty) ...[
                            const SizedBox(height: 28),
                            const Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Saved withdrawal accounts',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            ..._accounts.map(_savedAccountCard),
                          ],

                          const SizedBox(height: 40),
                        ],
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

  Widget _buildOptionCard({
    required String id,
    required String title,
    required Widget icon,
  }) {
    final isSelected = _selectedMethod == id;

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedMethod = id;
        });
        final screen = id == 'bank'
            ? AddBankAccountScreen(
                returnToWithdrawal: widget.returnToWithdrawal,
              )
            : AddUpiScreen(returnToWithdrawal: widget.returnToWithdrawal);
        Get.to(() => screen)?.then((_) => _loadAccounts());
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 30),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? const Color(0xFFD6C8FF)
                : const Color(0xFFE5E5E5),
            width: 1.5,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF6B4EFF).withValues(alpha: 0.08),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : [],
        ),
        child: Row(
          children: [
            SizedBox(width: 32, height: 32, child: Center(child: icon)),
            const SizedBox(width: 14),
            Text(
              title,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: Colors.black,
              ),
            ),
            const Spacer(),

            Container(
              width: 52,
              height: 28,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFFB18CFF)
                      : const Color(0xFFD0D0D0),
                  width: 1.5,
                ),
                color: isSelected
                    ? const Color(0xFFF3EFFF)
                    : const Color(0xFFF5F5F5),
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 200),
                alignment: isSelected
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected
                        ? const Color(0xFF6B4EFF)
                        : const Color(0xFF9E9E9E),
                  ),
                  child: Icon(
                    isSelected ? Icons.check : Icons.close,
                    size: 14,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _savedAccountCard(Map<String, dynamic> account) {
    final type = account['account_type']?.toString() ?? '';
    final isBank = type == 'bank';
    final id = int.tryParse(account['id']?.toString() ?? '');
    final verified =
        account['verification_status']?.toString().toLowerCase() == 'verified';
    final number = account['bank_account_number']?.toString() ?? '';
    final lastFour = number.length <= 4
        ? number
        : number.substring(number.length - 4);
    final value = isBank
        ? 'A/c •••• $lastFour'
        : account['upi_id']?.toString() ?? 'UPI account';
    return GestureDetector(
      onTap: id == null
          ? null
          : () async {
              await WalletApi.selectPayoutAccount(id);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Selected for withdrawals.')),
                );
              }
            },
      child: Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFF9F7FF),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2DCFF)),
        ),
        child: Row(
          children: [
            Icon(
              isBank
                  ? Icons.account_balance_outlined
                  : Icons.account_balance_wallet_outlined,
              color: const Color(0xFF6B4EFF),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isBank ? 'Bank Account' : 'UPI ID',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    value,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      color: Color(0xFF666666),
                    ),
                  ),
                  Text(
                    verified ? 'Verified' : 'Verification pending',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11,
                      color: verified
                          ? const Color(0xFF2E7D32)
                          : const Color(0xFFE65100),
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Remove account',
              onPressed: id == null || _removingAccountId != null
                  ? null
                  : () => _removeAccount(account),
              icon: _removingAccountId == id
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.delete_outline, color: Color(0xFFB3261E)),
            ),
          ],
        ),
      ),
    );
  }
}
