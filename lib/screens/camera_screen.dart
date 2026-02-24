import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import '../camera_data.dart';

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  CameraController? controller;

  @override
  void initState() {
    super.initState();
    if (cameras.isNotEmpty) {
      controller = CameraController(cameras[0], ResolutionPreset.max);
      controller!.initialize().then((_) {
        if (!mounted) return;
        setState(() {});
      });
    }
  }

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (controller == null || !controller!.value.isInitialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      body: Stack(
        children: [
          // 프리뷰가 화면 전체를 채우도록 SizedBox 적용
          SizedBox(
            width: double.infinity,
            height: double.infinity,
            child: CameraPreview(controller!),
          ),
          _buildCameraOverlay()
        ],
      ),
    );
  }

  Widget _buildCameraOverlay() {
    return Column(
      children: [
        Container(
          height: 120,
          width: double.infinity,
          color: Colors.black45,
          alignment: Alignment.bottomCenter,
          padding: const EdgeInsets.only(bottom: 20),
          child: const Text(
            "카메라에 얼굴을 인식해주세요",
            style: TextStyle(color: Colors.white, fontSize: 18),
          ),
        ),
        const Spacer(),
        _captureButton(),
      ],
    );
  }

  Widget _captureButton() {
    return Container(
      height: 180,
      width: double.infinity,
      color: Colors.black45,
      child: Center(
        child: GestureDetector(
          onTap: () async {
            try {
              // ⭐️ 핵심: 사진을 찍고 XFile 객체에 담습니다.
              final XFile picture = await controller!.takePicture();
              
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("촬영 완료!")),
                );
                // ⭐️ 핵심: 찍은 사진 데이터를 들고 이전 화면(갤러리)으로 돌아갑니다.
                Navigator.pop(context, picture);
              }
            } catch (e) {
              debugPrint("촬영 에러: $e");
            }
          },
          child: Container(
            width: 80,
            height: 80,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Container(
                width: 70,
                height: 70,
                decoration: const BoxDecoration(
                  color: Color(0xFFFF9F80),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}