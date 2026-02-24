// ---------- 초기 대비 추가: 전체 파일. Firebase Auth, 이메일/구글/카카오/네이버 로그인, Cloud Functions Custom Token 연동 ----------
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart' hide User;
import 'package:flutter_naver_login/flutter_naver_login.dart';

/// Firebase Auth + Google Sign-In + 카카오/네이버 로그인
class AuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final GoogleSignIn _googleSignIn = GoogleSignIn();
  static final _functions = FirebaseFunctions.instance;

  /// 현재 로그인된 Firebase 사용자 (없으면 null)
  User? get currentUser => _auth.currentUser;

  /// 이메일·비밀번호 로그인 (Firebase Auth)
  static Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    return await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  /// 구글 로그인 실행
  /// 성공 시 [UserCredential] 반환, 실패 시 예외 발생
  static Future<UserCredential?> signInWithGoogle() async {
    // 구글 로그인 플로우 시작
    final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
    if (googleUser == null) return null; // 사용자가 취소한 경우

    final GoogleSignInAuthentication googleAuth =
        await googleUser.authentication;

    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );

    return await _auth.signInWithCredential(credential);
  }

  /// 카카오 로그인 → Firebase Custom Token으로 로그인
  /// 성공 시 [UserCredential], 취소 시 null, 실패 시 예외
  static Future<UserCredential?> signInWithKakao() async {
    OAuthToken token;
    try {
      token = await UserApi.instance.loginWithKakaoTalk();
    } catch (_) {
      try {
        token = await UserApi.instance.loginWithKakaoAccount();
      } catch (e) {
        if (e.toString().contains('CANCELED') || e.toString().contains('canceled')) return null;
        rethrow;
      }
    }
    final callable = _functions.httpsCallable('signInWithKakaoToken');
    final result = await callable.call<Map<String, dynamic>>({'accessToken': token.accessToken});
    final customToken = result.data['token'] as String?;
    if (customToken == null || customToken.isEmpty) {
      throw Exception('카카오 로그인 토큰을 받지 못했습니다.');
    }
    return await _auth.signInWithCustomToken(customToken);
  }

  /// 네이버 로그인 → Firebase Custom Token으로 로그인
  /// 성공 시 [UserCredential], 취소 시 null, 실패 시 예외
  static Future<UserCredential?> signInWithNaver() async {
    String accessToken;
    try {
      await FlutterNaverLogin.logIn();
      final naverToken = await FlutterNaverLogin.getCurrentAccessToken();
      accessToken = naverToken.accessToken;
    } catch (_) {
      return null;
    }
    if (accessToken.isEmpty) throw Exception('네이버 액세스 토큰을 받지 못했습니다.');
    final callable = _functions.httpsCallable('signInWithNaverToken');
    final result = await callable.call<Map<String, dynamic>>({'accessToken': accessToken});
    final customToken = result.data['token'] as String?;
    if (customToken == null || customToken.isEmpty) {
      throw Exception('네이버 로그인 토큰을 받지 못했습니다.');
    }
    return await _auth.signInWithCustomToken(customToken);
  }

  /// 로그아웃 (Firebase + Google + 카카오 + 네이버)
  static Future<void> signOut() async {
    await Future.wait([
      _auth.signOut(),
      _googleSignIn.signOut(),
      UserApi.instance.logout(),
      FlutterNaverLogin.logOut(),
    ]);
  }
}
