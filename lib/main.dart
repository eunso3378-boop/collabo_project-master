import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:kakao_flutter_sdk_common/kakao_flutter_sdk_common.dart';
import 'package:camera/camera.dart'; // 카메라 패키지 추가

import 'package:emotion_app/screens/splash_screen.dart';
import 'camera_data.dart'; // 전역 카메라 리스트 파일 추가

const String _kakaoNativeAppKey = 'c90b8f28bb8ed547520cfcbbb75c1f77';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // ⭐️ 핵심: 앱 시작 전에 기기의 카메라들을 찾아 리스트에 넣어줍니다.
  try {
    cameras = await availableCameras();
  } catch (e) {
    debugPrint('카메라 초기화 에러: $e');
  }

  await Firebase.initializeApp();
  KakaoSdk.init(nativeAppKey: _kakaoNativeAppKey);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '마음봄',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFFF9F80)),
        useMaterial3: true,
        textTheme: GoogleFonts.nunitoTextTheme(),
      ),
      home: const SplashScreen(),
    );
  }
}