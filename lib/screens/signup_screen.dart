// ---------- 초기 대비 추가: 이메일 인증번호(6자리) 발송/재전송/타이머, 인증 후 회원가입 Callable 호출 및 자동 로그인 ----------
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/services.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:emotion_app/services/signup_service.dart';
import 'home_screen.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  // Colors
  static const Color bg = Color(0xFFFAF7F2);
  static const Color headerText = Color(0xFF4A3428);
  static const Color fieldBg = Color(0xFFFFF9F0);
  static const Color border = Color(0xFFE8DDD1);

  static const Color peachBtn = Color(0xFFFFD4BA);
  static const Color peachHover = Color(0xFFFFB89F);
  static const Color peachActive = Color(0xFFFFA080);

  static const Color primary = Color(0xFFFF9F80);
  static const Color errorRed = Color(0xFFC62828);

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  // Controllers
  final _emailCtrl = TextEditingController();
  final _pwCtrl = TextEditingController();
  final _pw2Ctrl = TextEditingController();
  final _nameCtrl = TextEditingController();

  // 생년월일
  final _yearCtrl = TextEditingController();
  int? _month;
  int? _day;

  // 인증번호
  final _codeCtrl = TextEditingController();
  bool _sentCode = false;
  bool _isSendingCode = false;  // 인증번호 발송 중
  bool _isSubmitting = false;   // 회원가입 제출 중

  // OTP 타이머: 3분(180초)
  Timer? _otpTimer;
  int _otpLeft = 0; // 남은 초
  bool _otpExpired = false;

  bool get _otpRunning => _otpLeft > 0;
  bool get _canResend => !_otpRunning; // 진행 중 재전송 불가, 0초면 가능

  // 에러 표시 플래그(빨간 테두리)
  bool _errEmail = false;
  bool _errPw = false;
  bool _errPw2 = false;
  bool _errName = false;
  bool _errYear = false;
  bool _errMonth = false;
  bool _errDay = false;
  bool _errCode = false;

  bool _isValidEmail(String email) {
    final e = email.trim();
    if (e.isEmpty) return false;
    return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(e);
  }

  bool get _pwLongEnough => _pwCtrl.text.trim().length >= 8;
  bool get _pwMatches => _pwCtrl.text == _pw2Ctrl.text;

  int? _parsedYear() {
    final t = _yearCtrl.text.trim();
    if (t.length != 4) return null;
    return int.tryParse(t);
  }

  List<int> _dayItems(int? year, int? month) {
    if (month == null) return List.generate(31, (i) => i + 1);
    if (month == 2) {
      final y = year ?? 2000;
      final isLeap = (y % 4 == 0 && y % 100 != 0) || (y % 400 == 0);
      final last = isLeap ? 29 : 28;
      return List.generate(last, (i) => i + 1);
    }
    if ([4, 6, 9, 11].contains(month)) {
      return List.generate(30, (i) => i + 1);
    }
    return List.generate(31, (i) => i + 1);
  }

  String _mmss(int sec) {
    final m = sec ~/ 60;
    final s = sec % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  void _startOtpTimer() {
    _otpTimer?.cancel();
    setState(() {
      _otpLeft = 180;
      _otpExpired = false;
      _sentCode = true;
      _errCode = false;
    });

    _otpTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_otpLeft <= 1) {
        t.cancel();
        setState(() {
          _otpLeft = 0;
          _otpExpired = true;
        });
      } else {
        setState(() => _otpLeft--);
      }
    });
  }

  Future<void> _sendCode() async {
    final email = _emailCtrl.text.trim();
    setState(() => _errEmail = false);

    if (!_isValidEmail(email)) {
      setState(() => _errEmail = true);
      return;
    }
    if (_otpRunning || _isSendingCode) return;

    setState(() => _isSendingCode = true);
    try {
      await SignupService.sendVerificationCode(email);
      if (!mounted) return;
      _startOtpTimer();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('인증번호가 $email로 발송되었습니다.'),
          backgroundColor: const Color(0xFF2E7D32),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      String msg = '인증번호 발송 실패';
      if (e is FirebaseFunctionsException) {
        if (e.message != null && e.message!.isNotEmpty) {
          msg = e.message!;
        } else if (e.code == 'internal') {
          msg = '서버 오류가 발생했습니다. Gmail 설정 또는 네트워크를 확인한 뒤 잠시 후 다시 시도해 주세요.';
        }
      } else {
        msg = '$msg: ${e.toString()}';
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: SignupScreen.errorRed,
          duration: const Duration(seconds: 5),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSendingCode = false);
    }
  }

  Future<void> _resendCode() async {
    final email = _emailCtrl.text.trim();
    setState(() => _errEmail = false);

    if (!_isValidEmail(email)) {
      setState(() => _errEmail = true);
      return;
    }
    if (!_canResend || _isSendingCode) return;

    setState(() => _isSendingCode = true);
    try {
      await SignupService.sendVerificationCode(email);
      if (!mounted) return;
      _startOtpTimer();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('인증번호가 다시 발송되었습니다.'),
          backgroundColor: const Color(0xFF2E7D32),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('재전송 실패: ${e.toString()}'),
          backgroundColor: SignupScreen.errorRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSendingCode = false);
    }
  }

  /// 입력 누락/오류 시 빨간 테두리만 표시 후 제출
  Future<void> _validateAndSubmit() async {
    final email = _emailCtrl.text.trim();
    final name = _nameCtrl.text.trim();
    final code = _codeCtrl.text.trim();

    final y = _parsedYear();
    final m = _month;
    final d = _day;

    bool eEmail = false,
        ePw = false,
        ePw2 = false,
        eName = false,
        eYear = false,
        eMonth = false,
        eDay = false,
        eCode = false;

    if (!_isValidEmail(email)) eEmail = true;

    if (!_pwLongEnough) ePw = true;
    if (_pw2Ctrl.text.isEmpty || !_pwMatches) ePw2 = true;

    if (name.isEmpty) eName = true;

    if (y == null) eYear = true;
    if (m == null) eMonth = true;
    if (d == null) eDay = true;

    // 이메일 인증(전송 + 만료 아님 + 입력)
    if (!_sentCode) eCode = true;
    if (_otpExpired) eCode = true;
    if (code.isEmpty) eCode = true;

    setState(() {
      _errEmail = eEmail;
      _errPw = ePw;
      _errPw2 = ePw2;
      _errName = eName;
      _errYear = eYear;
      _errMonth = eMonth;
      _errDay = eDay;
      _errCode = eCode;
    });

    final hasError =
        eEmail || ePw || ePw2 || eName || eYear || eMonth || eDay || eCode;

    if (hasError) return;

    setState(() => _isSubmitting = true);
    try {
      await SignupService.verifyCodeAndCreateUser(
        email: email,
        code: code,
        password: _pwCtrl.text,
        name: name,
        year: y!,
        month: m!,
        day: d!,
      );
      if (!mounted) return;
      await SignupService.signInAfterSignup(email, _pwCtrl.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('회원가입이 완료되었습니다.'),
          backgroundColor: Color(0xFF2E7D32),
        ),
      );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const MaumBomHome()),
      );
    } catch (e) {
      if (!mounted) return;
      String msg = '회원가입 실패';
      if (e is FirebaseFunctionsException) {
        if (e.message != null && e.message!.isNotEmpty) {
          msg = e.message!;
        } else if (e.code == 'already-exists') {
          msg = '이미 가입된 이메일입니다. 로그인 또는 비밀번호 찾기를 이용해 주세요.';
        } else {
          msg = '$msg (서버 오류: ${e.code})';
        }
      } else if (e is FirebaseAuthException) {
        if (e.code == 'email-already-in-use') {
          msg = '이미 가입된 이메일입니다. 로그인 또는 비밀번호 찾기를 이용해 주세요.';
        } else {
          msg = '$msg (로그인 오류: ${e.message ?? e.code})';
        }
      } else {
        msg = '$msg: ${e.toString()}';
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: SignupScreen.errorRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  void dispose() {
    _otpTimer?.cancel();
    _emailCtrl.dispose();
    _pwCtrl.dispose();
    _pw2Ctrl.dispose();
    _nameCtrl.dispose();
    _yearCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final year = _parsedYear();
    final days = _dayItems(year, _month);

    if (_day != null && !days.contains(_day)) {
      _day = null;
    }

    final sendText = _otpRunning ? '인증번호 전송(${_mmss(_otpLeft)})' : '인증번호 전송';

    return Scaffold(
      backgroundColor: SignupScreen.bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 6),

                  // Header
                  Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.arrow_back_ios_new_rounded),
                        iconSize: 18,
                        color: SignupScreen.headerText,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '회원가입',
                        style: GoogleFonts.nunito(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: SignupScreen.headerText,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // 이메일
                  const _Label('이메일'),
                  TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() => _errEmail = false),
                    style: _inputTextStyle(),
                    decoration: _inputDecoration(
                      '이메일을 입력하세요',
                      hasError: _errEmail,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 비밀번호 라벨(좌) + 상태 텍스트(우)
                  _LabelWithRightStatus(
                    leftText: '비밀번호',
                    rightText: _pwCtrl.text.isEmpty
                        ? ''
                        : (_pwLongEnough ? '조건 충족(8자 이상)' : '8자 이상 입력해주세요.'),
                    rightColor: _pwCtrl.text.isEmpty
                        ? const Color(0x00000000)
                        : (_pwLongEnough
                              ? const Color(0xFF2E7D32)
                              : SignupScreen.errorRed),
                  ),
                  TextField(
                    controller: _pwCtrl,
                    obscureText: true,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() {
                      _errPw = false;
                      _errPw2 = false;
                    }),
                    style: _inputTextStyle(),
                    decoration: _inputDecoration(
                      '비밀번호를 입력하세요',
                      hasError: _errPw,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 비밀번호 확인
                  const _Label('비밀번호 확인'),
                  TextField(
                    controller: _pw2Ctrl,
                    obscureText: true,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() => _errPw2 = false),
                    style: _inputTextStyle(),
                    decoration: _inputDecoration(
                      '비밀번호를 한 번 더 입력하세요',
                      hasError: _errPw2,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 이름
                  const _Label('이름'),
                  TextField(
                    controller: _nameCtrl,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() => _errName = false),
                    style: _inputTextStyle(),
                    decoration: _inputDecoration(
                      '이름을 입력하세요',
                      hasError: _errName,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 생년월일
                  const _Label('생년월일'),
                  Row(
                    children: [
                      Expanded(
                        flex: 5,
                        child: TextField(
                          controller: _yearCtrl,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          onChanged: (_) => setState(() => _errYear = false),
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(4),
                          ],
                          style: _inputTextStyle(),
                          decoration: _inputDecoration('연', hasError: _errYear),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 3,
                        child: _RoundedDropdown<int>(
                          hint: '월',
                          value: _month,
                          hasError: _errMonth,
                          items: List.generate(12, (i) => i + 1),
                          onChanged: (v) => setState(() {
                            _month = v;
                            _errMonth = false;
                          }),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 3,
                        child: _RoundedDropdown<int>(
                          hint: '일',
                          value: _day,
                          hasError: _errDay,
                          items: days,
                          onChanged: (v) => setState(() {
                            _day = v;
                            _errDay = false;
                          }),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // 이메일 인증
                  const _Label('이메일 인증'),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _codeCtrl,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.done,
                          onChanged: (_) => setState(() => _errCode = false),
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          style: _inputTextStyle(),
                          decoration: _inputDecoration(
                            '인증번호를 입력하세요',
                            hasError: _errCode,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),

                      _PeachSmallButton(
                        text: _isSendingCode ? '발송 중...' : sendText,
                        onPressed: _sendCode,
                        isDisabled: _otpRunning || _isSendingCode,
                      ),
                      const SizedBox(width: 10),

                      _PeachSmallButton(
                        text: '재전송',
                        onPressed: _resendCode,
                        isDisabled: !_canResend,
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // 상태표시(유효시간/만료)만 유지
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Text(
                      _otpRunning
                          ? '유효시간: ${_mmss(_otpLeft)}'
                          : (_otpExpired ? '인증번호가 만료되었습니다.' : ''),
                      style: GoogleFonts.nunito(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _otpExpired
                            ? SignupScreen.errorRed
                            : const Color(0xFF6D5C54),
                      ),
                    ),
                  ),

                  const SizedBox(height: 26),

                  // 회원가입 버튼
                  SizedBox(
                    width: double.infinity,
                    height: 58,
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : _validateAndSubmit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: SignupScreen.primary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                      ),
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : Text(
                              '회원가입',
                              style: GoogleFonts.nunito(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),

                  const SizedBox(height: 18),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6, bottom: 8),
      child: Text(
        text,
        style: GoogleFonts.nunito(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: SignupScreen.headerText,
        ),
      ),
    );
  }
}

/// 라벨(좌) + 상태 텍스트(우)
class _LabelWithRightStatus extends StatelessWidget {
  final String leftText;
  final String rightText;
  final Color rightColor;

  const _LabelWithRightStatus({
    required this.leftText,
    required this.rightText,
    required this.rightColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6, bottom: 8, right: 6),
      child: Row(
        children: [
          Text(
            leftText,
            style: GoogleFonts.nunito(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: SignupScreen.headerText,
            ),
          ),
          const Spacer(),
          if (rightText.isNotEmpty)
            Text(
              rightText,
              style: GoogleFonts.nunito(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: rightColor,
              ),
            ),
        ],
      ),
    );
  }
}

class _RoundedDropdown<T> extends StatelessWidget {
  final String hint;
  final T? value;
  final List<T> items;
  final ValueChanged<T?> onChanged;
  final bool hasError;

  const _RoundedDropdown({
    required this.hint,
    required this.value,
    required this.items,
    required this.onChanged,
    this.hasError = false,
  });

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: _inputDecoration(hint, hasError: hasError).copyWith(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          isExpanded: true,
          value: value,
          hint: Text(
            hint,
            style: GoogleFonts.nunito(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: const Color(0xFFB0A29A),
            ),
          ),
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: SignupScreen.headerText,
          ),
          items: items
              .map(
                (e) => DropdownMenuItem<T>(
                  value: e,
                  child: Text(
                    e.toString(),
                    style: _inputTextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              )
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _PeachSmallButton extends StatefulWidget {
  final String text;
  final VoidCallback onPressed;
  final bool isDisabled;

  const _PeachSmallButton({
    required this.text,
    required this.onPressed,
    this.isDisabled = false,
  });

  @override
  State<_PeachSmallButton> createState() => _PeachSmallButtonState();
}

class _PeachSmallButtonState extends State<_PeachSmallButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    Color bg = SignupScreen.peachBtn;
    if (widget.isDisabled) {
      bg = SignupScreen.peachBtn.withValues(alpha: 0.55);
    } else if (_pressed) {
      bg = SignupScreen.peachActive;
    } else if (_hovered) {
      bg = SignupScreen.peachHover;
    }

    return MouseRegion(
      onEnter: (_) {
        if (!widget.isDisabled) setState(() => _hovered = true);
      },
      onExit: (_) {
        if (!widget.isDisabled) setState(() => _hovered = false);
      },
      child: GestureDetector(
        onTapDown: (_) {
          if (!widget.isDisabled) setState(() => _pressed = true);
        },
        onTapCancel: () {
          if (!widget.isDisabled) setState(() => _pressed = false);
        },
        onTapUp: (_) {
          if (!widget.isDisabled) setState(() => _pressed = false);
        },
        child: SizedBox(
          height: 42,
          child: ElevatedButton(
            onPressed: widget.isDisabled ? null : widget.onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: bg,
              disabledBackgroundColor: bg,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
            ),
            child: Text(
              widget.text,
              style: GoogleFonts.nunito(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: SignupScreen.headerText,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

TextStyle _inputTextStyle({FontWeight fontWeight = FontWeight.w700}) {
  return GoogleFonts.nunito(
    fontSize: 14,
    fontWeight: fontWeight,
    color: SignupScreen.headerText,
  );
}

InputDecoration _inputDecoration(String hintText, {bool hasError = false}) {
  final borderColor = hasError ? SignupScreen.errorRed : SignupScreen.border;

  return InputDecoration(
    filled: true,
    fillColor: SignupScreen.fieldBg,
    hintText: hintText,
    hintStyle: GoogleFonts.nunito(
      fontSize: 14,
      fontWeight: FontWeight.w700,
      color: const Color(0xFFB0A29A),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(30),
      borderSide: BorderSide(color: borderColor),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(30),
      borderSide: BorderSide(
        color: hasError ? SignupScreen.errorRed : SignupScreen.primary,
        width: 1.4,
      ),
    ),
  );
}
