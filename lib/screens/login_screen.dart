// ---------- 초기 대비 추가: 이메일/비밀번호 로그인, 회원가입/비밀번호 찾기 링크, 구글/카카오/네이버 소셜 로그인 버튼 ----------
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:emotion_app/services/auth_service.dart';
import 'signup_screen.dart';
import 'forgot_password_screen.dart';
import 'home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // 색상
  Color get _bgColor => const Color(0xFFFAF7F2);
  Color get _primaryColor => const Color(0xFFFF9F80);
  Color get _inputBgColor => const Color(0xFFFFF9F0);
  Color get _borderColor => const Color(0xFFE8DDD1);

  double get _gapAfterLoginButton => 22;

  ButtonStyle get _linkButtonStyle => TextButton.styleFrom(
    padding: EdgeInsets.zero,
    minimumSize: Size.zero,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
  );

  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  final FocusNode _emailFocusNode = FocusNode();
  final FocusNode _passwordFocusNode = FocusNode();

  bool _isLoading = false;

  // 에러 상태(하이라이트용)
  String? _emailErrorText;
  String? _passwordErrorText;

  @override
  void dispose() {
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _clearErrors() {
    if (_emailErrorText == null && _passwordErrorText == null) return;
    setState(() {
      _emailErrorText = null;
      _passwordErrorText = null;
    });
  }

  bool _isValidEmail(String email) {
    final r = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
    return r.hasMatch(email);
  }

  Future<void> _onLoginPressed() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    setState(() {
      _emailErrorText = null;
      _passwordErrorText = null;
    });

    if (email.isEmpty) {
      setState(() => _emailErrorText = '이메일을 입력해주세요.');
      FocusScope.of(context).requestFocus(_emailFocusNode);
      return;
    }
    if (!_isValidEmail(email)) {
      setState(() => _emailErrorText = '이메일이 올바르지 않습니다.');
      FocusScope.of(context).requestFocus(_emailFocusNode);
      return;
    }
    if (password.isEmpty) {
      setState(() => _passwordErrorText = '비밀번호를 입력해주세요.');
      FocusScope.of(context).requestFocus(_passwordFocusNode);
      return;
    }

    setState(() => _isLoading = true);

    try {
      await AuthService.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const MaumBomHome()),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      String? emailErr;
      String? pwErr;
      switch (e.code) {
        case 'user-not-found':
        case 'invalid-email':
          emailErr = '등록되지 않은 이메일이거나 형식이 올바르지 않습니다.';
          break;
        case 'wrong-password':
        case 'invalid-credential':
          emailErr = '이메일 또는 비밀번호가 올바르지 않습니다.';
          pwErr = '이메일 또는 비밀번호가 올바르지 않습니다.';
          break;
        case 'user-disabled':
          emailErr = '비활성화된 계정입니다.';
          break;
        case 'too-many-requests':
          emailErr = '요청이 너무 많습니다. 잠시 후 다시 시도해 주세요.';
          break;
        default:
          emailErr = e.message ?? '로그인에 실패했습니다.';
      }
      setState(() {
        _emailErrorText = emailErr;
        _passwordErrorText = pwErr;
      });
      if (pwErr != null) {
        _passwordController.clear();
        FocusScope.of(context).requestFocus(_passwordFocusNode);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _emailErrorText = '로그인에 실패했습니다.';
        _passwordErrorText = null;
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _onKakaoSignInPressed() async {
    setState(() => _isLoading = true);
    try {
      final credential = await AuthService.signInWithKakao();
      if (!mounted) return;
      if (credential == null) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const MaumBomHome()),
      );
    } catch (e) {
      if (!mounted) return;
      String msg = '카카오 로그인 실패';
      if (e is FirebaseFunctionsException) {
        msg = e.message ?? '${e.code}: 서버 오류';
      } else {
        msg = '$msg: ${e.toString()}';
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 5),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _onNaverSignInPressed() async {
    setState(() => _isLoading = true);
    try {
      final credential = await AuthService.signInWithNaver();
      if (!mounted) return;
      if (credential == null) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const MaumBomHome()),
      );
    } catch (e) {
      if (!mounted) return;
      String msg = '네이버 로그인 실패';
      if (e is FirebaseFunctionsException) {
        msg = e.message ?? '${e.code}: 서버 오류';
      } else {
        msg = '$msg: ${e.toString()}';
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 5),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _onGoogleSignInPressed() async {
    setState(() => _isLoading = true);
    try {
      final credential = await AuthService.signInWithGoogle();
      if (!mounted) return;
      if (credential == null) {
        // 사용자가 로그인 취소
        return;
      }
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const MaumBomHome()),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('구글 로그인 실패: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openForgotPassword() async {
    final resultEmail = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const ForgotPasswordScreen()),
    );

    if (!mounted) return;

    if (resultEmail != null && resultEmail.trim().isNotEmpty) {
      _emailController.text = resultEmail.trim();
      _passwordController.clear();
      _clearErrors();
      FocusScope.of(context).requestFocus(_passwordFocusNode);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                children: [
                  const SizedBox(height: 32),

                  Text(
                    '마음봄',
                    style: GoogleFonts.jua(fontSize: 32, color: _primaryColor),
                  ),
                  const SizedBox(height: 40),

                  // 이메일
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '이메일',
                      style: GoogleFonts.nunito(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF4A3428),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  _InputField(
                    controller: _emailController,
                    focusNode: _emailFocusNode,
                    nextFocusNode: _passwordFocusNode,
                    hintText: '이메일을 입력하세요',
                    inputBgColor: _inputBgColor,
                    borderColor: _borderColor,
                    primaryColor: _primaryColor,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    errorText: _emailErrorText,
                    onChanged: (_) {
                      if (_emailErrorText != null) _clearErrors();
                    },
                  ),
                  const SizedBox(height: 24),

                  // 비밀번호
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '비밀번호',
                      style: GoogleFonts.nunito(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF4A3428),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  _InputField(
                    controller: _passwordController,
                    focusNode: _passwordFocusNode,
                    hintText: '비밀번호를 입력하세요',
                    obscureText: true,
                    inputBgColor: _inputBgColor,
                    borderColor: _borderColor,
                    primaryColor: _primaryColor,
                    keyboardType: TextInputType.visiblePassword,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _onLoginPressed(),
                    errorText: _passwordErrorText,
                    onChanged: (_) {
                      if (_passwordErrorText != null) _clearErrors();
                    },
                  ),
                  const SizedBox(height: 32),

                  // 로그인 버튼
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _onLoginPressed,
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
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            )
                          : Text(
                              '로그인',
                              style: GoogleFonts.nunito(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),

                  SizedBox(height: _gapAfterLoginButton),

                  // 회원가입 | 비밀번호 찾기
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      TextButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const SignupScreen(),
                            ),
                          );
                        },
                        style: _linkButtonStyle,
                        child: Text(
                          '회원가입',
                          style: GoogleFonts.nunito(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _primaryColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '|',
                        style: GoogleFonts.nunito(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF8C7A68),
                        ),
                      ),
                      const SizedBox(width: 12),
                      TextButton(
                        onPressed: _openForgotPassword,
                        style: _linkButtonStyle,
                        child: Text(
                          '비밀번호 찾기',
                          style: GoogleFonts.nunito(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _primaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),

                  SizedBox(height: _gapAfterLoginButton),

                  // 간편 로그인 구분선
                  Row(
                    children: [
                      Expanded(child: Divider(color: _borderColor)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          '간편 로그인',
                          style: GoogleFonts.nunito(
                            fontSize: 14,
                            color: const Color(0xFF8C7A68),
                          ),
                        ),
                      ),
                      Expanded(child: Divider(color: _borderColor)),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // 소셜 로그인 버튼
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _SocialLoginButton(
                        iconPath: 'assets/icons/kakao.png',
                        backgroundColor: const Color(0xFFFEE500),
                        borderColor: Colors.transparent,
                        onTap: _isLoading ? null : _onKakaoSignInPressed,
                      ),
                      const SizedBox(width: 24),
                      _SocialLoginButton(
                        iconPath: 'assets/icons/naver.png',
                        backgroundColor: const Color(0xFF03C75A),
                        borderColor: Colors.transparent,
                        onTap: _isLoading ? null : _onNaverSignInPressed,
                      ),
                      const SizedBox(width: 24),
                      _SocialLoginButton(
                        iconPath: 'assets/icons/google.png',
                        backgroundColor: Colors.white,
                        borderColor: const Color(0xFFE8DDD1),
                        onTap: _isLoading ? null : _onGoogleSignInPressed,
                      ),
                    ],
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InputField extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final bool obscureText;
  final Color inputBgColor;
  final Color borderColor;
  final Color primaryColor;

  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  final FocusNode? focusNode;
  final FocusNode? nextFocusNode;

  final String? errorText;
  final ValueChanged<String>? onChanged;

  const _InputField({
    required this.controller,
    required this.hintText,
    required this.inputBgColor,
    required this.borderColor,
    required this.primaryColor,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.focusNode,
    this.nextFocusNode,
    this.errorText,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      onChanged: onChanged,
      onEditingComplete: () {
        if (nextFocusNode != null) {
          FocusScope.of(context).requestFocus(nextFocusNode);
        } else {
          FocusScope.of(context).unfocus();
        }
      },
      style: GoogleFonts.nunito(fontSize: 14, color: const Color(0xFF4A3428)),
      decoration: InputDecoration(
        errorText: errorText,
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
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(color: Colors.redAccent, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(color: Colors.redAccent, width: 1.6),
        ),
      ),
    );
  }
}

class _SocialLoginButton extends StatelessWidget {
  final String iconPath;
  final Color backgroundColor;
  final Color borderColor;
  final VoidCallback? onTap;

  const _SocialLoginButton({
    required this.iconPath,
    required this.backgroundColor,
    required this.borderColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          color: backgroundColor,
          shape: BoxShape.circle,
          border: Border.all(color: borderColor),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Center(
          child: Image.asset(
            iconPath,
            width: 64,
            height: 64,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Icon(Icons.login),
          ),
        ),
      ),
    );
  }
}
