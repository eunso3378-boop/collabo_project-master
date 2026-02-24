import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:camera/camera.dart'; // XFile 사용을 위해 추가
import 'dart:io';

// 카메라 화면 불러옴
import 'camera_screen.dart'; 

class GalleryScreen extends StatefulWidget {
  final String userName;
  const GalleryScreen({super.key, required this.userName});

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  final List<XFile> _images = [];
  final ImagePicker _picker = ImagePicker();

  // 1. 휴대폰 기기 내 갤러리(앨범) 열기
  Future<void> _pickFromGallery() async {
    final List<XFile> selected = await _picker.pickMultiImage();
    if (selected.isNotEmpty) {
      setState(() => _images.addAll(selected));
    }
    if (mounted) Navigator.pop(context); // 팝업 닫기
  }

  // 2. 직접 만든 커스텀 카메라(CameraScreen) 열기
  Future<void> _openCustomCamera() async {
    if (mounted) Navigator.pop(context); // 팝업 먼저 닫기

    // CameraScreen으로 화면을 이동하고, 촬영이 끝나면 반환된 사진을 기다림
    final XFile? photo = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CameraScreen()),
    );

    // 반환된 사진이 있다면 갤러리 리스트에 추가
    if (photo != null) {
      setState(() => _images.add(photo));
    }
  }

  void _showPickerOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera, size: 30, color: Color(0xFFFF9F80)),
                title: const Text('직접 촬영하기', style: TextStyle(fontSize: 18)),
                onTap: _openCustomCamera, // 커스텀 카메라로 연결
              ),
              ListTile(
                leading: const Icon(Icons.photo_library, size: 30, color: Color(0xFFFF9F80)),
                title: const Text('기기 갤러리에서 선택', style: TextStyle(fontSize: 18)),
                onTap: _pickFromGallery, // 폰 갤러리로 연결
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF9F0),
      appBar: AppBar(
        title: Text('${widget.userName} 갤러리'),
        backgroundColor: const Color(0xFFFF9F80),
        actions: [
          IconButton(
            onPressed: _showPickerOptions,
            icon: const Icon(Icons.add_a_photo),
          ),
        ],
      ),
      body: _images.isEmpty
          ? const Center(
              child: Text(
                "기록된 사진이 없습니다.",
                style: TextStyle(fontSize: 18, color: Colors.grey),
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(10),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
              ),
              itemCount: _images.length,
              itemBuilder: (context, index) => ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.file(File(_images[index].path), fit: BoxFit.cover),
              ),
            ),
    );
  }
}