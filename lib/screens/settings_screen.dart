// ---------- 초기 대비 추가: 로그아웃 시 AuthService.signOut() 호출 후 로그인 화면으로 이동 ----------
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:emotion_app/services/auth_service.dart';
import 'login_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  // Colors (요청값)
  static const Color headerBorder = Color(0xFFFFE4D6);
  static const Color headerText = Color(0xFF4A3428);

  static const Color cardBorder = Color(0xFFFFE4D6);
  static const Color cardBg = Colors.white;

  static const Color dangerText = Color(0xFFDC2626);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        // 배경 그라디언트 #FFF8F3 → #FFEEE7
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFF8F3), Color(0xFFFFEEE7)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // 헤더(흰 → 웜아이보리 그라디언트 + 하단 테두리)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFFFFFFF), Color(0xFFFFF8F3)],
                  ),
                  border: Border(
                    bottom: BorderSide(color: headerBorder, width: 1),
                  ),
                ),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back_ios_new_rounded),
                      iconSize: 18,
                      color: headerText,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '설정',
                      style: GoogleFonts.nunito(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: headerText,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    // 앱 알림(토글)
                    _SettingCard(
                      icon: Icons.notifications_none_rounded,
                      iconGradient: const LinearGradient(
                        colors: [Color(0xFFFF7A5C), Color(0xFFFF9580)],
                      ),
                      title: '앱 알림',
                      trailing: const _PeachSwitch(),
                      onTap: null,
                    ),
                    const SizedBox(height: 12),

                    // 회원 정보 / 계정
                    _SettingCard(
                      icon: Icons.person_outline_rounded,
                      iconGradient: const LinearGradient(
                        colors: [Color(0xFFFFB4A0), Color(0xFFFF9580)],
                      ),
                      title: '회원 정보 / 계정',
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: Color(0xFFB0A29A),
                      ),
                      onTap: () {
                        // TODO: 회원 정보 화면으로 이동 (나중에 연결)
                      },
                    ),
                    const SizedBox(height: 12),

                    // 로그아웃 ( 누르면 로그인 화면으로)
                    _SettingCard(
                      icon: Icons.logout_rounded,
                      iconGradient: const LinearGradient(
                        colors: [Color(0xFFFFC4B5), Color(0xFFFFB4A0)],
                      ),
                      title: '로그아웃',
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: Color(0xFFB0A29A),
                      ),
                      onTap: () async {
                        await AuthService.signOut();
                        if (!context.mounted) return;
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const LoginScreen(),
                          ),
                          (route) => false,
                        );
                      },
                    ),
                    const SizedBox(height: 12),

                    // 회원 탈퇴(빨강)
                    _SettingCard(
                      icon: Icons.warning_amber_rounded,
                      iconGradient: const LinearGradient(
                        colors: [Color(0xFFF87171), Color(0xFFEF4444)],
                      ),
                      title: '회원 탈퇴',
                      titleColor: dangerText,
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: Color(0xFFB0A29A),
                      ),
                      onTap: () {
                        // TODO: 회원 탈퇴 확인 다이얼로그/화면 (나중에 연결)
                      },
                    ),

                    const SizedBox(height: 40),

                    // 버전 뱃지
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: cardBorder),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Text(
                          '마음봄 v1.0.0',
                          style: GoogleFonts.nunito(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFFFF9F80),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),
                  ],
                ),
              ),

              // 하단 네비게이션(디자인용)
              const _BottomNav(),
            ],
          ),
        ),
      ),
    );
  }
}

/// 설정 카드(아이템)
class _SettingCard extends StatelessWidget {
  final IconData icon;
  final LinearGradient iconGradient;
  final String title;
  final Color? titleColor;
  final Widget trailing;
  final VoidCallback? onTap;

  const _SettingCard({
    required this.icon,
    required this.iconGradient,
    required this.title,
    required this.trailing,
    this.titleColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: SettingsScreen.cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: SettingsScreen.cardBorder),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            // 원형 그라디언트 아이콘
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: iconGradient,
              ),
              child: Icon(icon, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 12),

            Expanded(
              child: Text(
                title,
                style: GoogleFonts.nunito(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: titleColor ?? SettingsScreen.headerText,
                ),
              ),
            ),

            trailing,
          ],
        ),
      ),
    );
  }
}

/// 앱 알림 토글
class _PeachSwitch extends StatefulWidget {
  const _PeachSwitch();

  @override
  State<_PeachSwitch> createState() => _PeachSwitchState();
}

class _PeachSwitchState extends State<_PeachSwitch> {
  bool _value = true;

  @override
  Widget build(BuildContext context) {
    return Switch(
      value: _value,
      onChanged: (v) => setState(() => _value = v),
      activeThumbColor: Colors.white,
      activeTrackColor: const Color(0xFFFF9F80),
      inactiveThumbColor: Colors.white,
      inactiveTrackColor: const Color(0xFFE8DDD1),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

/// 하단 네비게이션(이미지 느낌만)
class _BottomNav extends StatelessWidget {
  const _BottomNav();

  @override
  Widget build(BuildContext context) {
    const border = Color(0xFFFFE4D6);
    const text = Color(0xFFB0A29A);

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: border)),
      ),
      padding: const EdgeInsets.only(top: 10, bottom: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: const [
          _NavItem(icon: Icons.camera_alt_outlined, label: '카메라', color: text),
          _NavItem(
            icon: Icons.home_rounded,
            label: '홈',
            color: Color(0xFFFF9F80),
          ),
          _NavItem(icon: Icons.people_alt_outlined, label: '보호자', color: text),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 4),
        Text(
          label,
          style: GoogleFonts.nunito(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    );
  }
}
