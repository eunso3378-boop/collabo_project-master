// ---------- 초기 대비 추가: 전체 파일. 이메일 인증번호 발송/검증 및 회원가입용 Cloud Functions Callable 호출 ----------
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// 이메일 인증번호 발송·검증 및 회원가입을 위한 서버(Callable) 호출
class SignupService {
  static final _functions = FirebaseFunctions.instance;

  /// 이메일로 6자리 인증번호 발송 요청
  /// 성공 시 true, 실패 시 예외 발생
  static Future<void> sendVerificationCode(String email) async {
    await _functions.httpsCallable('sendEmailVerificationCode').call(
      <String, dynamic>{'email': email.trim()},
    );
  }

  /// 인증번호 검증 후 Firebase 계정 생성
  /// 성공 시 완료, 실패 시 예외 발생
  static Future<void> verifyCodeAndCreateUser({
    required String email,
    required String code,
    required String password,
    required String name,
    required int year,
    required int month,
    required int day,
  }) async {
    await _functions.httpsCallable('verifyCodeAndCreateUser').call(
      <String, dynamic>{
        'email': email.trim(),
        'code': code.trim(),
        'password': password,
        'name': name.trim(),
        'year': year,
        'month': month,
        'day': day,
      },
    );
  }

  /// 회원가입 완료 후 앱에서 로그인 처리 (서버에서 계정 생성 후 호출)
  static Future<UserCredential> signInAfterSignup(String email, String password) {
    return FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }
}
