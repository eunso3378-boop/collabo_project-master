// ---------- 초기 대비 추가: 로그인 성공 후 진입하는 홈 화면(기존 UI 유지) ----------
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'camera_screen.dart';
import 'gallery_screen.dart';

class MaumBomHome extends StatelessWidget {
  const MaumBomHome({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF9F0),
      body: Center(
        child: Container(
          key: const Key('main_home_container'),
          width: 412,
          height: 917,
          clipBehavior: Clip.hardEdge,
          decoration: const BoxDecoration(color: Color(0xFFFFF9F0)),
          child: Stack(
            children: [
              Positioned.fill(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      _buildHeader(),
                      const SizedBox(height: 30),
                      _buildStatusButtons(),
                      const SizedBox(height: 30),
                      _buildElderlyList(context),
                      const SizedBox(height: 100),
                    ],
                  ),
                ),
              ),
              _buildBottomBar(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      height: 172,
      decoration: const BoxDecoration(
        color: Color(0xFFFF9F80),
        boxShadow: [
          BoxShadow(
            color: Color(0x3F000000),
            blurRadius: 4,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Center(
        child: Text(
          '마음봄',
          style: GoogleFonts.jua(color: Colors.white, fontSize: 36),
        ),
      ),
    );
  }

  Widget _buildStatusButtons() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: ['주간', '야간']
          .map(
            (text) => Container(
              margin: const EdgeInsets.symmetric(horizontal: 10),
              width: 100,
              height: 50,
              decoration: BoxDecoration(
                color: const Color(0xFFFF9F80),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                child: Text(text, style: const TextStyle(fontSize: 16)),
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildElderlyList(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _elderlyCard(context, '김ㅇㅇ 어르신', 'assets/kim.jpg'),
          _elderlyCard(context, '이ㅇㅇ 어르신', 'assets/lee.jpg'),
        ],
      ),
    );
  }

  Widget _elderlyCard(BuildContext context, String name, String imagePath) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => GalleryScreen(userName: name)),
      ),
      child: Container(
        width: 170,
        height: 250,
        decoration: BoxDecoration(
          color: Colors.black12,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(15),
                ),
                child: Image.asset(
                  imagePath,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      const Center(child: Icon(Icons.person, size: 80)),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Text(
                name,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    return Positioned(
      left: 0,
      bottom: 0,
      child: Container(
        width: 412, // 부모 컨테이너와 동일한 너비
        height: 70,
        color: const Color(0xFFFF9F80),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            IconButton(
              icon: const Icon(Icons.camera_alt, color: Colors.white, size: 30),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CameraScreen()),
              ),
            ),
            const Icon(Icons.home, color: Colors.white, size: 30),
            const Icon(Icons.share, color: Colors.white, size: 30),
          ],
        ),
      ),
    );
  }
}
