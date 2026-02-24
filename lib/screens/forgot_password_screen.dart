// ---------- 초기 대비 추가: 비밀번호 찾기 3단계(이메일 입력 → 인증코드 확인 → 새 비밀번호 설정), Callable 연동 ----------
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:emotion_app/services/forgot_password_service.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

enum _Step { email, code, reset }

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  // LoginScreen 톤과 동일
  Color get _bgColor => const Color(0xFFFAF7F2);
  Color get _primaryColor => const Color(0xFFFF9F80);
  Color get _inputBgColor => const Color(0xFFFFF9F0);
  Color get _borderColor => const Color(0xFFE8DDD1);

  // Controllers
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  final _newPwController = TextEditingController();
  final _confirmPwController = TextEditingController();

  // State
  _Step _step = _Step.email;
  bool _isLoading = false;

  // Step2 timers
  Timer? _codeTimer;
  int _secondsLeft = 0; // 인증 제한 시간(초)

  Timer? _resendCooldownTimer;
  int _resendCooldownLeft = 0; // 재전송 쿨다운(초)

  @override
  void dispose() {
    _codeTimer?.cancel();
    _resendCooldownTimer?.cancel();
    _emailController.dispose();
    _codeController.dispose();
    _newPwController.dispose();
    _confirmPwController.dispose();
    super.dispose();
  }

  // ---------- Utils ----------
  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  bool _isValidEmail(String email) {
    final r = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
    return r.hasMatch(email);
  }

  String _formatMMSS(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _startCodeTimer({int seconds = 180}) {
    _codeTimer?.cancel();
    setState(() => _secondsLeft = seconds);

    _codeTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_secondsLeft <= 1) {
        t.cancel();
        setState(() => _secondsLeft = 0);
        _showSnack('인증 시간이 만료되었습니다. 인증코드를 다시 보내주세요.');
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  void _startResendCooldown({int seconds = 30}) {
    _resendCooldownTimer?.cancel();
    setState(() => _resendCooldownLeft = seconds);

    _resendCooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_resendCooldownLeft <= 1) {
        t.cancel();
        setState(() => _resendCooldownLeft = 0);
      } else {
        setState(() => _resendCooldownLeft--);
      }
    });
  }

  void _goToStep(_Step next) {
    setState(() => _step = next);
  }

  // 뒤로가기 UX(단계별로 한 단계씩 뒤로)
  void _handleBack() {
    if (_isLoading) return;

    if (_step == _Step.reset) {
      _goToStep(_Step.code);
      return;
    }
    if (_step == _Step.code) {
      _goToStep(_Step.email);
      return;
    }
    Navigator.pop(context);
  }

  Future<void> _sendCode({required bool isResend}) async {
    final email = _emailController.text.trim();

    if (email.isEmpty) {
      _showSnack('이메일을 입력해주세요.');
      return;
    }
    if (!_isValidEmail(email)) {
      _showSnack('이메일이 올바르지 않습니다.');
      return;
    }
    if (isResend && _resendCooldownLeft > 0) return;

    setState(() => _isLoading = true);
    try {
      await ForgotPasswordService.sendPasswordResetCode(email);

      if (!mounted) return;

      _goToStep(_Step.code);
      _startCodeTimer(seconds: 180);
      _startResendCooldown(seconds: 30);

      _showSnack(isResend ? '인증코드를 다시 보냈어요.' : '등록된 이메일이라면 인증코드를 보냈어요.');
    } catch (e) {
      if (!mounted) return;
      String msg = '인증코드 전송에 실패했습니다.';
      if (e is FirebaseFunctionsException) {
        if (e.message != null && e.message!.isNotEmpty) msg = e.message!;
      } else {
        msg = '$msg ${e.toString()}';
      }
      _showSnack(msg);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _verifyCode() async {
    final code = _codeController.text.trim();

    if (_secondsLeft == 0) {
      _showSnack('인증 시간이 만료되었습니다. 다시 보내기를 눌러주세요.');
      return;
    }
    if (code.length != 6) {
      _showSnack('인증코드 6자리를 입력해주세요.');
      return;
    }

    // 인증코드 검증은 비밀번호 재설정 시(다음 단계) 서버에서 함께 수행
    _goToStep(_Step.reset);
    _showSnack('새 비밀번호를 입력해주세요.');
  }

  Future<void> _resetPassword() async {
    final newPw = _newPwController.text;
    final confirm = _confirmPwController.text;

    if (newPw.isEmpty || confirm.isEmpty) {
      _showSnack('새 비밀번호와 확인을 모두 입력해주세요.');
      return;
    }
    if (newPw.length < 8) {
      _showSnack('비밀번호는 8자 이상으로 설정해주세요.');
      return;
    }
    if (newPw != confirm) {
      _showSnack('비밀번호가 서로 일치하지 않습니다.');
      return;
    }

    final email = _emailController.text.trim();
    final code = _codeController.text.trim();

    setState(() => _isLoading = true);
    try {
      await ForgotPasswordService.verifyCodeAndResetPassword(
        email: email,
        code: code,
        newPassword: newPw,
      );

      if (!mounted) return;

      await showDialog<void>(
        context: context,
        builder: (_) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            '변경 완료',
            style: GoogleFonts.nunito(fontWeight: FontWeight.w900),
          ),
          content: Text(
            '비밀번호가 변경되었습니다.\n새 비밀번호로 로그인해주세요.',
            style: GoogleFonts.nunito(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                '확인',
                style: GoogleFonts.nunito(
                  fontWeight: FontWeight.w900,
                  color: _primaryColor,
                ),
              ),
            ),
          ],
        ),
      );

      if (mounted) Navigator.pop(context, email);
    } catch (e) {
      if (!mounted) return;
      String msg = '비밀번호 변경 중 오류가 발생했습니다.';
      if (e is FirebaseFunctionsException) {
        if (e.message != null && e.message!.isNotEmpty) msg = e.message!;
      } else {
        msg = '$msg ${e.toString()}';
      }
      _showSnack(msg);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ---------- UI ----------
  @override
  Widget build(BuildContext context) {
    final email = _emailController.text.trim();

    return PopScope(
      canPop: _step == _Step.email, // 2/3단계에서는 pop 막고 단계만 뒤로
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleBack();
      },
      child: Scaffold(
        backgroundColor: _bgColor,
        appBar: AppBar(
          backgroundColor: _bgColor,
          elevation: 0,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            color: const Color(0xFF4A3428),
            onPressed: _handleBack,
          ),
          title: Text(
            '비밀번호 찾기',
            style: GoogleFonts.nunito(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF4A3428),
            ),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 18),
              child: Column(
                children: [
                  _StepIndicator(
                    step: _step,
                    primaryColor: _primaryColor,
                    borderColor: _borderColor,
                  ),
                  const SizedBox(height: 18),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOut,
                    switchOutCurve: Curves.easeIn,
                    child: _step == _Step.email
                        ? _buildStepEmail()
                        : _step == _Step.code
                        ? _buildStepCode(email)
                        : _buildStepReset(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepEmail() {
    return Column(
      key: const ValueKey('step_email'),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          '가입 시 사용한 이메일을 입력해주세요.',
          textAlign: TextAlign.center,
          style: GoogleFonts.nunito(
            fontSize: 14,
            color: const Color(0xFF8C7A68),
          ),
        ),
        const SizedBox(height: 28),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            '이메일',
            style: GoogleFonts.nunito(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF4A3428),
            ),
          ),
        ),
        const SizedBox(height: 8),
        _RoundInputField(
          controller: _emailController,
          hintText: '예: mindbom@example.com',
          inputBgColor: _inputBgColor,
          borderColor: _borderColor,
          primaryColor: _primaryColor,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _sendCode(isResend: false),
        ),
        const SizedBox(height: 26),
        SizedBox(
          width: double.infinity,
          height: 56,
          child: ElevatedButton(
            onPressed: _isLoading ? null : () => _sendCode(isResend: false),
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryColor,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
            child: _isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : Text(
                    '인증 메일 보내기',
                    style: GoogleFonts.nunito(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          '메일이 오지 않으면 스팸함도 확인해주세요.',
          style: GoogleFonts.nunito(
            fontSize: 12.5,
            color: const Color(0xFF8C7A68),
          ),
        ),
      ],
    );
  }

  Widget _buildStepCode(String email) {
    return Column(
      key: const ValueKey('step_code'),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _borderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.mail_outline, color: _primaryColor),
                  const SizedBox(width: 8),
                  Text(
                    '인증코드를 확인해주세요',
                    style: GoogleFonts.nunito(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFF4A3428),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                email,
                textAlign: TextAlign.center,
                style: GoogleFonts.nunito(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF8C7A68),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _secondsLeft > 0
                    ? '남은 시간: ${_formatMMSS(_secondsLeft)}'
                    : '인증 시간이 만료되었습니다.',
                style: GoogleFonts.nunito(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: _secondsLeft > 0
                      ? const Color(0xFF8C7A68)
                      : Colors.redAccent,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            '인증코드',
            style: GoogleFonts.nunito(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF4A3428),
            ),
          ),
        ),
        const SizedBox(height: 8),
        _RoundInputField(
          controller: _codeController,
          hintText: '6자리 숫자 입력',
          inputBgColor: _inputBgColor,
          borderColor: _borderColor,
          primaryColor: _primaryColor,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          maxLength: 6,
          onSubmitted: (_) => _verifyCode(),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          height: 56,
          child: ElevatedButton(
            onPressed: _isLoading ? null : _verifyCode,
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryColor,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
            child: _isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : Text(
                    '확인',
                    style: GoogleFonts.nunito(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: (_isLoading || _resendCooldownLeft > 0)
              ? null
              : () => _sendCode(isResend: true),
          child: Text(
            _resendCooldownLeft > 0
                ? '다시 보내기 (${_resendCooldownLeft}s)'
                : '인증코드 다시 보내기',
            style: GoogleFonts.nunito(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: _primaryColor,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '메일이 오지 않으면 스팸함도 확인해주세요.',
          textAlign: TextAlign.center,
          style: GoogleFonts.nunito(
            fontSize: 12.5,
            color: const Color(0xFF8C7A68),
          ),
        ),
      ],
    );
  }

  Widget _buildStepReset() {
    return Column(
      key: const ValueKey('step_reset'),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          '새 비밀번호를 설정해주세요.',
          textAlign: TextAlign.center,
          style: GoogleFonts.nunito(
            fontSize: 14,
            color: const Color(0xFF8C7A68),
          ),
        ),
        const SizedBox(height: 24),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            '새 비밀번호',
            style: GoogleFonts.nunito(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF4A3428),
            ),
          ),
        ),
        const SizedBox(height: 8),
        _RoundInputField(
          controller: _newPwController,
          hintText: '8자 이상',
          inputBgColor: _inputBgColor,
          borderColor: _borderColor,
          primaryColor: _primaryColor,
          keyboardType: TextInputType.visiblePassword,
          textInputAction: TextInputAction.next,
          obscureText: true,
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            '새 비밀번호 확인',
            style: GoogleFonts.nunito(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF4A3428),
            ),
          ),
        ),
        const SizedBox(height: 8),
        _RoundInputField(
          controller: _confirmPwController,
          hintText: '비밀번호를 다시 입력',
          inputBgColor: _inputBgColor,
          borderColor: _borderColor,
          primaryColor: _primaryColor,
          keyboardType: TextInputType.visiblePassword,
          textInputAction: TextInputAction.done,
          obscureText: true,
          onSubmitted: (_) => _resetPassword(),
        ),
        const SizedBox(height: 26),
        SizedBox(
          width: double.infinity,
          height: 56,
          child: ElevatedButton(
            onPressed: _isLoading ? null : _resetPassword,
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryColor,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
            child: _isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : Text(
                    '비밀번호 변경',
                    style: GoogleFonts.nunito(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          '비밀번호는 8자 이상으로 설정해주세요.',
          style: GoogleFonts.nunito(
            fontSize: 12.5,
            color: const Color(0xFF8C7A68),
          ),
        ),
      ],
    );
  }
}

class _RoundInputField extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final Color inputBgColor;
  final Color borderColor;
  final Color primaryColor;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final bool obscureText;
  final int? maxLength;

  const _RoundInputField({
    required this.controller,
    required this.hintText,
    required this.inputBgColor,
    required this.borderColor,
    required this.primaryColor,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.obscureText = false,
    this.maxLength,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      maxLength: maxLength,
      style: GoogleFonts.nunito(fontSize: 14, color: const Color(0xFF4A3428)),
      decoration: InputDecoration(
        counterText: '',
        filled: true,
        fillColor: inputBgColor,
        hintText: hintText,
        hintStyle: GoogleFonts.nunito(
          fontSize: 14,
          color: const Color(0xFFB0A29A),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 16,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: BorderSide(color: primaryColor, width: 1.5),
        ),
      ),
    );
  }
}

class _StepIndicator extends StatelessWidget {
  final _Step step;
  final Color primaryColor;
  final Color borderColor;

  const _StepIndicator({
    required this.step,
    required this.primaryColor,
    required this.borderColor,
  });

  int get _index => step == _Step.email
      ? 0
      : step == _Step.code
      ? 1
      : 2;

  @override
  Widget build(BuildContext context) {
    Widget dot(bool active) => Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: active ? primaryColor : Colors.white,
        border: Border.all(color: active ? primaryColor : borderColor),
        shape: BoxShape.circle,
      ),
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        dot(_index >= 0),
        const SizedBox(width: 10),
        dot(_index >= 1),
        const SizedBox(width: 10),
        dot(_index >= 2),
      ],
    );
  }
}
