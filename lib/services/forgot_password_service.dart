// ---------- 초기 대비 추가: 전체 파일. 비밀번호 찾기용 인증번호 발송/검증 및 재설정 Callable 호출 ----------
import 'package:cloud_functions/cloud_functions.dart';

/// 비밀번호 찾기: 이메일 인증번호 발송·검증 및 비밀번호 재설정
class ForgotPasswordService {
  static final _functions = FirebaseFunctions.instance;

  /// 이메일로 6자리 인증번호 발송 (가입된 이메일일 때만 실제 발송)
  static Future<void> sendPasswordResetCode(String email) async {
    await _functions.httpsCallable('sendPasswordResetCode').call(
      <String, dynamic>{'email': email.trim()},
    );
  }

  /// 인증번호 검증 후 비밀번호 재설정
  static Future<void> verifyCodeAndResetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await _functions.httpsCallable('verifyCodeAndResetPassword').call(
      <String, dynamic>{
        'email': email.trim(),
        'code': code.trim(),
        'newPassword': newPassword,
      },
    );
  }
}
