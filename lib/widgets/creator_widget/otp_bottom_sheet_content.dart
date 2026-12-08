import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:snaapii/widgets/custom_button.dart';

import '../../services/auth_api.dart';

class OtpBottomSheetContent extends StatefulWidget {
  final VoidCallback onVerified;
  final Future<void> Function(String code)? onVerifyCode;
  final Future<String?> Function()? onResendCode;
  final String? mobileNumber;

  const OtpBottomSheetContent({
    super.key,
    required this.onVerified,
    this.onVerifyCode,
    this.onResendCode,
    this.mobileNumber,
  });

  @override
  State<OtpBottomSheetContent> createState() => _OtpBottomSheetContentState();
}

class _OtpBottomSheetContentState extends State<OtpBottomSheetContent> {
  final List<TextEditingController> _controllers = List.generate(
    6,
    (_) => TextEditingController(),
  );
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());
  int _resendSeconds = 59;
  Timer? _timer;
  String? _mobileNumber;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _mobileNumber = widget.mobileNumber;
    _startTimer();
    for (int i = 0; i < 6; i++) {
      final index = i;
      _focusNodes[index].onKeyEvent = (node, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.backspace &&
            _controllers[index].text.isEmpty &&
            index > 0) {
          _focusNodes[index - 1].requestFocus();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      };
    }
  }

  void _startTimer() {
    _resendSeconds = 59;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_resendSeconds > 0) {
        if (mounted) {
          setState(() {
            _resendSeconds--;
          });
        }
      } else {
        _timer?.cancel();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (var controller in _controllers) {
      controller.dispose();
    }
    for (var node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _onChanged(String value, int index) {
    if (value.isNotEmpty) {
      if (index < 5) {
        _focusNodes[index + 1].requestFocus();
      } else {
        _focusNodes[index].unfocus();
      }
    }
  }

  Future<void> _verify() async {
    if (_busy) return;
    final verify = widget.onVerifyCode;
    if (verify == null) {
      widget.onVerified();
      return;
    }
    final code = _controllers.map((controller) => controller.text).join();
    if (code.length != 6) {
      setState(() => _error = 'Enter the 6-digit code.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await verify(code);
      if (mounted) widget.onVerified();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    if (_busy || _resendSeconds != 0) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final mobile = await widget.onResendCode?.call();
      if (!mounted) return;
      if (mobile != null) _mobileNumber = mobile;
      for (final controller in _controllers) {
        controller.clear();
      }
      setState(_startTimer);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: Container(
        padding: EdgeInsets.only(
          left: 24.0,
          right: 24.0,
          top: 28.0,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24.0,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Text(
                'OTP Authentication',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E1A34),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _mobileNumber == null
                    ? 'Enter the code sent to your registered mobile number.'
                    : 'Enter the code sent to $_mobileNumber.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: Color(0xFF6B7280),
                ),
              ),
              const SizedBox(height: 24),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(6, (index) {
                  return Flexible(
                    child: Container(
                      margin: EdgeInsets.only(right: index == 5 ? 0 : 4),
                      width: 44,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: const Color(0xFF9CA3AF),
                          width: 1.2,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: TextField(
                        enabled: !_busy,
                        controller: _controllers[index],
                        focusNode: _focusNodes[index],
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(1),
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1E1A34),
                        ),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                          isDense: true,
                        ),
                        onChanged: (value) => _onChanged(value, index),
                        onSubmitted: (_) => _verify(),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 24),

              if (_resendSeconds == 0)
                TextButton(
                  onPressed: _busy ? null : _resend,
                  child: const Text('Resend OTP'),
                )
              else
                Text.rich(
                  TextSpan(
                    text: 'Resend OTP in ',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF6B7280),
                    ),
                    children: [
                      TextSpan(
                        text: '${_resendSeconds}s',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1E1A34),
                        ),
                      ),
                    ],
                  ),
                ),
              if (_error case final error?)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    error,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 24),

              CustomButton(
                text: _busy ? 'Please wait…' : 'Verify',
                isGradient: true,
                width: double.infinity,
                fontSize: 16.0,
                textColor: Colors.white,
                onTap: _verify,
              ),
              const SizedBox(height: 16),

              const Text(
                'By tapping Verify, you accept this collaboration agreement.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11.5, color: Color(0xFF6B7280)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
