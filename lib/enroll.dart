// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:io';
import 'package:face_recoganizer/ENV.dart';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/services.dart';
import 'dart:typed_data';
import 'theme_utils.dart';

class Enroll extends StatefulWidget {
  final String? initialStaffId;
  final String? initialName;
  const Enroll({super.key, this.initialStaffId, this.initialName});

  @override
  State<Enroll> createState() => _EnrollState();
}

class _EnrollState extends State<Enroll> with TickerProviderStateMixin {
  final TextEditingController _staffIdController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  int _currentStep = 0;
  final List<XFile> _images = [];
  bool _isFlashing = false;
  String? _feedbackMessage;
  
  CameraController? _cameraController;
  bool _isFrontCamera = true;
  bool _isCameraReady = false;
  final ImagePicker _picker = ImagePicker();

  late AnimationController _pulseController;

  final List<String> _instructions = [
    '📸 Casual photo',
    '😐 Straight photo',
    '⬆️ Slightly top',
    '😐 Straight photo',
    '⬇️ Slightly bottom',
    '😐 Straight photo',
    '➡️ Slightly right',
    '😐 Straight photo',
    '⬅️ Slightly left',
    '😐 Straight photo',
  ];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );
    _pulseController.repeat(reverse: true);
    // Don't init camera here to prevent resource locking on app start
    if (widget.initialStaffId != null) {
      _staffIdController.text = widget.initialStaffId!;
    }
    if (widget.initialName != null) {
      _nameController.text = widget.initialName!;
    }
  }

  Future<void> _stopCamera() async {
    try {
      await _cameraController?.dispose();
    } catch (e) {
      debugPrint("Error stopping camera: $e");
    } finally {
      if (mounted) {
        setState(() {
          _cameraController = null;
          _isCameraReady = false;
        });
      } else {
        _cameraController = null;
        _isCameraReady = false;
      }
    }
  }

  @override
  void dispose() {
    _stopCamera();
    _pulseController.dispose();
    _staffIdController.dispose();
    _nameController.dispose();
    super.dispose();
  }


  Future<void> _requestPermissions() async {
    final statuses = await [
      Permission.camera,
      Permission.storage,
    ].request();

    if (statuses[Permission.camera]!.isGranted) {
      _initializeCameraSafe();
    }
  }

  Future<void> _initializeCameraSafe() async {
    try {
      final cameras = await availableCameras();
      if (!mounted) return;
      if (cameras.isEmpty) return;

      final camera = _isFrontCamera && cameras.length > 1 ? cameras[1] : cameras[0];

      final controller = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }

      _cameraController = controller;
      setState(() => _isCameraReady = true);
    } catch (e) {
      debugPrint("Camera Error: $e");
      if (mounted) setState(() => _isCameraReady = false);
    }
  }

  void _switchCamera() async {
    await _stopCamera();
    setState(() {
      _isFrontCamera = !_isFrontCamera;
    });
    await _initializeCameraSafe();
  }

  Future<void> _takePhoto() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return;

    try {
      final photo = await _cameraController!.takePicture();
      setState(() {
        _isFlashing = true;
        _images.add(photo);
        _feedbackMessage = "Captured ${_images.length}/10";
      });

      Future.delayed(const Duration(milliseconds: 100), () {
        if (mounted) setState(() => _isFlashing = false);
      });
      Future.delayed(const Duration(milliseconds: 800), () {
        if (mounted) setState(() => _feedbackMessage = null);
      });
      
      if (_images.length >= 10) {
        _submitEnrollment();
      }
    } catch (e) {
      _showSnackBar("Capture failed", isError: true);
    }
  }

  Future<void> _pickFromGallery() async {
    try {
      final List<XFile> picked = await _picker.pickMultiImage();
      if (picked.isNotEmpty) {
        final remaining = 10 - _images.length;
        setState(() {
          _images.addAll(picked.take(remaining));
        });
        if (_images.length >= 10) {
          _submitEnrollment();
        }
      }
    } catch (e) {
      _showSnackBar("Gallery access failed", isError: true);
    }
  }

  Future<void> _submitEnrollment() async {
    // Pause preview to save resources and prevent "black screen" glitches
    await _cameraController?.pausePreview();
    
    setState(() {
      _currentStep = 2; 
    });

    try {
      final uri = Uri.parse("$env/enroll_staff");
      final request = http.MultipartRequest("POST", uri);
      request.fields["staff_id"] = _staffIdController.text;
      request.fields["name"] = _nameController.text;
      request.fields["department"] = "General"; // Default or add input

      for (final img in _images) {
        request.files.add(await http.MultipartFile.fromPath("images", img.path));
      }

      final response = await request.send();
      final resBody = await response.stream.bytesToString();

      if (response.statusCode == 200) {
        if (mounted) {
           _stopCamera(); // Done with camera
           setState(() => _currentStep = 3);
        }
      } else {
        _showSnackBar("Enroll Failed: $resBody", isError: true);
        await _cameraController?.resumePreview();
        setState(() {
          _currentStep = 1; // Go back to camera
          _images.clear(); 
        });
      }
    } catch (e) {
      _showSnackBar("Network Error: $e", isError: true);
      await _cameraController?.resumePreview();
      setState(() {
        _currentStep = 1;
      });
    }
  }

  void _showSnackBar(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.redAccent : Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _proceedToCamera() {
    if (_formKey.currentState!.validate()) {
      FocusScope.of(context).unfocus();
      setState(() => _currentStep = 1);
      _requestPermissions(); // Init camera only when needed
    }
  }

  // ================= UI BUILDERS =================

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : AppTheme.darkText;

    if (_currentStep == 1) {
       return Scaffold(
         backgroundColor: Colors.black,
         body: _buildBody(),
       );
    }

    if (_currentStep == 3) {
      return BackgroundScaffold(body: _buildBody());
    }

    return BackgroundScaffold(
      appBar: AppBar(
        title: Text(
          _currentStep == 0 ? "New Enrollment" : "Enrolling...",
          style: TextStyle(color: textColor),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: textColor),
        leading: _currentStep != 0
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () {
                  if (_currentStep == 1) _stopCamera();
                  setState(() => _currentStep = 0);
                },
              )
            : IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.pop(context),
              ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    switch (_currentStep) {
      case 0:
        return _buildInputStep();
      case 1:
        return _buildCameraStep();
      case 2:
        return _buildLoadingStep();
      default:
        return const SizedBox();
    }
  }

  Widget _buildInputStep() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : AppTheme.darkText;
    final subTextColor = isDark ? Colors.white70 : Colors.black54;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: GlassContainer(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 20),
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppTheme.accentColor.withOpacity(0.2),
                      shape: BoxShape.circle,
                      border: Border.all(color: AppTheme.accentColor.withOpacity(0.5), width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.accentColor.withOpacity(0.3),
                          blurRadius: 20,
                          spreadRadius: 5,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.person_add,
                      size: 60,
                      color: AppTheme.accentColor,
                    ),
                  ),
                ),
                const SizedBox(height: 40),
                Text(
                  "Staff Details",
                  style: TextStyle(
                    fontSize: 28, 
                    fontWeight: FontWeight.bold,
                    color: textColor,
                    letterSpacing: 1.2,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  "Enter the details of the staff member to enroll.",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: subTextColor, fontSize: 16),
                ),
                const SizedBox(height: 40),
                _buildGlassTextField(
                  controller: _staffIdController,
                  label: "Staff ID",
                  icon: Icons.badge,
                  isDark: isDark,
                  textColor: textColor,
                  subTextColor: subTextColor,
                ),
                const SizedBox(height: 20),
                _buildGlassTextField(
                  controller: _nameController,
                  label: "Full Name",
                  icon: Icons.person,
                  isDark: isDark,
                  textColor: textColor,
                  subTextColor: subTextColor,
                ),
                const SizedBox(height: 40),
                GestureDetector(
                  onTap: _proceedToCamera,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    decoration: BoxDecoration(
                      gradient: AppTheme.buttonGradient,
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.accentColor.withOpacity(0.4),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Text(
                        "Continue to Face Scan",
                        style: TextStyle(
                          fontSize: 18, 
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  
  Widget _buildGlassTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required bool isDark,
    required Color textColor,
    required Color subTextColor,
  }) {
    return TextFormField(
      controller: controller,
      style: TextStyle(color: textColor),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: subTextColor),
        prefixIcon: Icon(icon, color: subTextColor),
        filled: true,
        fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.1)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: AppTheme.accentColor),
        ),
      ),
      validator: (v) => v!.isEmpty ? "Required" : null,
    );
  }

  Widget _buildCameraStep() {
    if (!_isCameraReady) {
      return Container(
        color: Colors.black,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: AppTheme.accentColor),
              const SizedBox(height: 20),
              const Text("Initializing Camera...", style: TextStyle(color: Colors.white)),
              const SizedBox(height: 20),
               TextButton(
                onPressed: _pickFromGallery, 
                child: const Text("Or Pick from Gallery", style: TextStyle(color: Colors.white70))
              ),
            ],
          ),
        ),
      );
    }

    final progress = _images.length / 10.0;
    final instructionIndex = _images.length.clamp(0, _instructions.length - 1);

    return Column(
      children: [
        // Camera Preview & Overlay (3/4 of screen)
        Expanded(
          flex: 3,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Camera Preview
              Transform(
                alignment: Alignment.center,
                transform: _isFrontCamera ? Matrix4.diagonal3Values(-1.0, 1.0, 1.0) : Matrix4.identity(),
                child: CameraPreview(_cameraController!),
              ),

              // Overlay (Professional Style from Verify)
              ColorFiltered(
                colorFilter: ColorFilter.mode(
                  Colors.black.withOpacity(0.7),
                  BlendMode.srcOut,
                ),
                child: Stack(
                  children: [
                    Container(
                      decoration: const BoxDecoration(
                        color: Colors.black,
                        backgroundBlendMode: BlendMode.dstOut,
                      ),
                    ),
                    Center(
                      child: Container(
                        width: 280,
                        height: 380,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.all(Radius.elliptical(140, 190)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              
              // Active Border
              Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: 280,
                  height: 380,
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.all(Radius.elliptical(140, 190)),
                    border: Border.all(
                      color: Colors.greenAccent.withOpacity(0.5),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.greenAccent.withOpacity(0.2),
                        blurRadius: 10,
                        spreadRadius: 2,
                      )
                    ],
                  ),
                ),
              ),

              // Header (Top)
              SafeArea(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back, color: Colors.white),
                          onPressed: () {
                            _stopCamera();
                            setState(() => _currentStep = 0);
                          },
                        ),
                        GlassContainer(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          borderRadius: 20,
                          blur: 10,
                          width: null, // Auto width
                          child: Text(
                            "${_images.length}/10 Scanned",
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: Icon(_isFrontCamera ? Icons.camera_rear : Icons.camera_front, color: Colors.white),
                          onPressed: _switchCamera,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Flash Effect
              if (_isFlashing)
                Container(
                  color: Colors.white.withOpacity(0.8),
                ),

              // Feedback Message
              if (_feedbackMessage != null)
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.black87,
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: Colors.greenAccent),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.check_circle, color: Colors.greenAccent),
                        const SizedBox(width: 10),
                        Text(
                          _feedbackMessage!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),

        // Controls (Bottom 1/4)
        Expanded(
          flex: 1,
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFF141E30),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.5),
                  blurRadius: 20,
                  spreadRadius: 5,
                  offset: const Offset(0, -5),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  // Instruction
                  GlassContainer(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    borderRadius: 20,
                    blur: 5,
                    width: null,
                    child: Text(
                      _instructions[instructionIndex],
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  // Capture Button
                  GestureDetector(
                    onTap: _takePhoto,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 80,
                          height: 80,
                          child: CircularProgressIndicator(
                            value: progress,
                            valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.accentColor),
                            strokeWidth: 5,
                            backgroundColor: Colors.white10,
                          ),
                        ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          width: 65,
                          height: 65,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.white.withOpacity(0.3),
                                blurRadius: 15,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: const Icon(Icons.camera_alt, size: 32, color: Colors.black87),
                        ),
                      ],
                    ),
                  ),

                  // Gallery
                  TextButton.icon(
                    onPressed: _pickFromGallery,
                    icon: const Icon(Icons.photo_library, color: Colors.white60),
                    label: const Text(
                      "Upload from Gallery", 
                      style: TextStyle(color: Colors.white60, fontSize: 14)
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      backgroundColor: Colors.white.withOpacity(0.05),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLoadingStep() {
    return Center(
      child: GlassContainer(
        margin: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: AppTheme.accentColor),
            const SizedBox(height: 30),
            Text(
              "Enrolling ${_nameController.text}...",
              style: const TextStyle(
                fontSize: 20, 
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            const Text(
              "Please wait while we process the images.",
              style: TextStyle(color: Colors.white70),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
