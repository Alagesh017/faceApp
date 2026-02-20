// ignore_for_file: deprecated_member_use

import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:permission_handler/permission_handler.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;
import 'package:path_provider/path_provider.dart';
import 'package:flutter/services.dart';
import 'dart:typed_data';
import 'dart:ui'; // For ImageFilter

import 'ENV.dart';
import 'theme_utils.dart';

class Verify extends StatefulWidget {
  const Verify({super.key});

  @override
  State<Verify> createState() => _VerifyState();
}

class _VerifyState extends State<Verify> {
  // State
  int _currentStep = 0; // 0: Start, 1: Camera, 2: Result
  bool _loading = false;
  bool _isFlashing = false;
  
  // OpenCV
  cv.CascadeClassifier? _classifier;
  bool _isProcessing = false;
  
  // Face Alignment State
  bool _isAligned = false;
  DateTime? _alignmentStartTime;
  int _missedFrames = 0;

  // Camera
  CameraController? _cameraController;
  bool _isFrontCamera = true;
  bool _isCameraReady = false;
  final ImagePicker _picker = ImagePicker();
  XFile? _capturedImage;

  // Result Data
  String? _result; // MATCH or NO MATCH
  String? _name;
  String? _staffId;
  double? _similarity;

  @override
  void initState() {
    super.initState();
    _loadClassifier();
  }

  bool _isDisposed = false;

  Future<void> _stopCamera() async {
    try {
      if (_cameraController != null) {
        if (_currentStep == 1 && _cameraController!.value.isStreamingImages) {
           await _cameraController!.stopImageStream();
        }
        await _cameraController!.dispose();
      }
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
    _isDisposed = true;
    _stopCamera();
    _classifier?.dispose();
    super.dispose();
  }

  bool _isRequestingPermissions = false;
  Future<void> _ensurePermissionsAndInitialize() async {
    if (_isRequestingPermissions) return;
    _isRequestingPermissions = true;
    try {
      final statuses = await [Permission.camera, Permission.storage].request();
      final camGranted = statuses[Permission.camera]?.isGranted ?? false;
      if (camGranted) {
        await _initializeCameraSafe();
      } else {
        _showSnackBar("Camera permission denied", isError: true);
        if (mounted) setState(() => _currentStep = 0);
      }
    } finally {
      _isRequestingPermissions = false;
    }
  }

  Future<void> _initializeCameraSafe() async {
    await _stopCamera(); // Ensure previous controller is disposed
    try {
      final cameras = await availableCameras();
      if (!mounted) return;
      if (cameras.isEmpty) return;

      final camera = _isFrontCamera && cameras.length > 1 ? cameras[1] : cameras[0];

      final controller = CameraController(
        camera,
        ResolutionPreset.low,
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
      if (_currentStep == 1) _startImageStream();
    } catch (e) {
      debugPrint("Camera Error: $e");
      if (mounted) setState(() => _isCameraReady = false);
    }
  }

  void _switchCamera() async {
    if (_cameraController != null) await _cameraController!.dispose();
    setState(() {
      _isFrontCamera = !_isFrontCamera;
      _isCameraReady = false;
    });
    await _initializeCameraSafe();
  }

  Future<void> _takePhoto() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return;

    try {
      final photo = await _cameraController!.takePicture();
      setState(() {
        _capturedImage = photo;
        _isFlashing = true;
      });
      
      Future.delayed(const Duration(milliseconds: 100), () {
        if (mounted) {
          setState(() => _isFlashing = false);
          _verifyFace(photo.path);
        }
      });
    } catch (e) {
      _showSnackBar("Capture failed", isError: true);
    }
  }

  Future<void> _pickFromGallery() async {
    try {
      final XFile? picked = await _picker.pickImage(source: ImageSource.gallery);
      if (picked != null) {
        setState(() {
          _capturedImage = picked;
        });
        _verifyFace(picked.path);
      }
    } catch (e) {
      _showSnackBar("Gallery access failed", isError: true);
    }
  }

  Future<void> _verifyFace(String imagePath) async {
    setState(() {
      _currentStep = 2; // Show loading/result
      _loading = true;
    });

    try {
      final uri = Uri.parse("$env/verify_face");
      final request = http.MultipartRequest("POST", uri);

      request.files.add(await http.MultipartFile.fromPath("image", imagePath));

      final response = await request.send();
      final responseBody = await response.stream.bytesToString();
      final data = jsonDecode(responseBody);

      if (response.statusCode == 200 && data["status"] == "MATCH") {
        setState(() {
          _result = "MATCH";
          _staffId = data["staff_id"];
          _name = data["name"];
          _similarity = data["similarity"]?.toDouble();
        });
      } else {
        setState(() {
          _result = "NO MATCH";
          _similarity = data["best_similarity"]?.toDouble();
        });
      }
    } catch (e) {
      _showSnackBar("Verification Failed: $e", isError: true);
      setState(() => _currentStep = 1); // Go back to camera on error?
    } finally {
      setState(() => _loading = false);
    }
  }

  void _reset() {
    _stopCamera();
    setState(() {
      _currentStep = 0;
      _capturedImage = null;
      _result = null;
      _name = null;
      _staffId = null;
      _similarity = null;
    });
  }
  
  void _startVerification() {
    setState(() => _currentStep = 1);
    _ensurePermissionsAndInitialize();
  }

  Future<void> _loadClassifier() async {
    try {
      final byteData = await rootBundle.load('assets/haarcascade_frontalface_default.xml');
      final appDocDir = await getApplicationDocumentsDirectory();
      final file = File('${appDocDir.path}/haarcascade_frontalface_default.xml');
      await file.writeAsBytes(byteData.buffer.asUint8List());
      
      final classifier = cv.CascadeClassifier.fromFile(file.path);
      if (!mounted) {
        classifier.dispose();
        return;
      }
      _classifier = classifier;
    } catch (e) {
      debugPrint("Error loading classifier: $e");
    }
  }

  void _startImageStream() {
    _cameraController?.startImageStream(_processCameraImage);
  }

  void _processCameraImage(CameraImage image) async {
    if (_isDisposed || _isProcessing || _classifier == null || _currentStep != 1) return;
    _isProcessing = true;

    cv.Mat? mat;
    try {
      final int width = image.width;
      final int height = image.height;
      final Uint8List yBytes = image.planes[0].bytes;

      mat = cv.Mat.fromList(height, width, cv.MatType.CV_8UC1, yBytes);

      if (_cameraController != null) {
        final sensorOrientation = _cameraController!.description.sensorOrientation;
        if (sensorOrientation == 90) {
           var rotated = cv.rotate(mat, cv.ROTATE_90_CLOCKWISE);
           mat.dispose();
           mat = rotated;
        } else if (sensorOrientation == 270) {
           var rotated = cv.rotate(mat, cv.ROTATE_90_COUNTERCLOCKWISE);
           mat.dispose();
           mat = rotated;
        } else if (sensorOrientation == 180) {
           var rotated = cv.rotate(mat, cv.ROTATE_180);
           mat.dispose();
           mat = rotated;
        }
      }

      final faces = _classifier!.detectMultiScale(
        mat,
        scaleFactor: 1.1,
        minNeighbors: 3,
        minSize: (60, 60),
      );

      bool currentlyAligned = false;
      if (faces.isNotEmpty) {
        final face = faces.first;
        if (_isFaceAligned(face, mat.cols, mat.rows)) {
           currentlyAligned = true;
        }
      }

      if (currentlyAligned) {
        _missedFrames = 0; // Reset miss counter
        if (!_isAligned) {
          if (mounted) {
            setState(() {
              _isAligned = true;
              _alignmentStartTime = DateTime.now();
            });
          }
        } else {
          if (_alignmentStartTime != null) {
            final elapsed = DateTime.now().difference(_alignmentStartTime!).inMilliseconds;
            if (elapsed >= 2000) {
              await _cameraController?.stopImageStream();
              if (mounted) {
                _takePhoto();
              }
            }
          }
        }
      } else {
        if (_isAligned) {
          _missedFrames++;
          // Allow a grace period of 10 frames (approx 300ms) before resetting
          // This prevents flickering if detection is lost for a split second
          if (_missedFrames > 10) { 
            if (mounted) {
              setState(() {
                _isAligned = false;
                _alignmentStartTime = null;
                _missedFrames = 0;
              });
            }
          }
        }
      }
    } catch (e) {
      debugPrint("OpenCV Error: $e");
    } finally {
      mat?.dispose();
      _isProcessing = false;
    }
  }

  bool _isFaceAligned(cv.Rect face, int imgWidth, int imgHeight) {
    double faceCX = face.x + face.width / 2;
    double faceCY = face.y + face.height / 2;
    double imgCX = imgWidth / 2;
    double imgCY = imgHeight / 2;

    // Increased tolerance for better UX
    if ((faceCX - imgCX).abs() > imgWidth * 0.2) return false; // Was 0.15
    if ((faceCY - imgCY).abs() > imgHeight * 0.2) return false; // Was 0.15
    if (face.width < imgWidth * 0.2) return false; // Was 0.25

    return true;
  }

  void _showSnackBar(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? Colors.redAccent : Colors.green,
    ));
  }

  // ================= UI =================

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : AppTheme.darkText;

    return PopScope(
      canPop: _currentStep == 0,
      onPopInvoked: (didPop) async {
        if (didPop) return;
        if (_currentStep == 1 || _currentStep == 2) {
          _reset();
        }
      },
      child: _buildScaffold(context, textColor),
    );
  }

  Widget _buildScaffold(BuildContext context, Color textColor) {
    if (_currentStep == 1) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: _buildBody(),
      );
    }

    return BackgroundScaffold(
      appBar: AppBar(
        title: Text(
          _currentStep == 0 ? "Face Verification" : "Result",
          style: TextStyle(color: textColor),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: textColor),
        leading: _currentStep == 2 
          ? IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: _reset,
            ) 
          : null,
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    switch (_currentStep) {
      case 0:
        return _buildStartScreen();
      case 1:
        return _buildCameraScreen();
      case 2:
        return _buildResultScreen();
      default:
        return const SizedBox();
    }
  }

  Widget _buildStartScreen() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : AppTheme.darkText;
    final subTextColor = isDark ? Colors.white70 : Colors.black54;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: GlassContainer(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(30),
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
                  Icons.face_retouching_natural,
                  size: 80,
                  color: AppTheme.accentColor,
                ),
              ),
              const SizedBox(height: 40),
              Text(
                "Verify Identity",
                style: TextStyle(
                  fontSize: 28, 
                  fontWeight: FontWeight.bold,
                  color: textColor,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                "Proceed to scan your face for attendance verification.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: subTextColor,
                  fontSize: 16,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 40),
              
              // Glassy Button for Start
              GestureDetector(
                onTap: _startVerification,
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
                      "Start Scanning",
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
              
              const SizedBox(height: 20),
              
              // Glassy Outline Button for Gallery
              GestureDetector(
                onTap: _pickFromGallery,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: isDark ? Colors.white30 : Colors.black26),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.photo_library_outlined, color: textColor),
                      const SizedBox(width: 10),
                      Text(
                        "Verify from Photo",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCameraScreen() {
     if (!_isCameraReady) {
      return Container(
        color: Colors.black,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 20),
              const Text("Initializing Camera...", style: TextStyle(color: Colors.white)),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _pickFromGallery, 
                child: const Text("Or Pick from Gallery")
              ),
            ],
          ),
        ),
      );
    }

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

              // Overlay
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

              // Active Border & UI
              Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: 280,
                  height: 380,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.all(Radius.elliptical(140, 190)),
                    border: Border.all(
                      color: _isAligned ? Colors.greenAccent : Colors.white.withOpacity(0.3),
                      width: _isAligned ? 5 : 2,
                    ),
                    // boxShadow: _isAligned ? [
                    //   BoxShadow(
                    //     color: Colors.greenAccent.withOpacity(0.5),
                    //     blurRadius: 20,
                    //     spreadRadius: 5,
                    //   )
                    // ] : [],
                  ),
                ),
              ),
              
              if (_isAligned)
                Positioned(
                  top: MediaQuery.of(context).size.height * 0.15,
                  left: 0, 
                  right: 0,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(color: Colors.greenAccent, width: 1),
                      ),
                      child: const Text(
                        "Hold Still (2s)...",
                        style: TextStyle(
                          color: Colors.greenAccent,
                          fontSize: 18, 
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2
                        ),
                      ),
                    ),
                  ),
                ),

              // Header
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
                        const Text(
                          "Scan Face",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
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
            ],
          ),
        ),

        // Controls (Bottom 1/4)
        Expanded(
          flex: 1,
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFF141E30), // Dark background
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
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white.withOpacity(0.1)),
                    ),
                    child: const Text(
                      "Look straight at the camera",
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.5,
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
                            value: _isProcessing ? null : 0, // Show progress if processing? Or just static
                            valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.accentColor),
                            strokeWidth: 4,
                            backgroundColor: Colors.white10,
                          ),
                        ),
                        Container(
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

  Widget _buildResultScreen() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : AppTheme.darkText;
    final subTextColor = isDark ? Colors.white70 : Colors.black54;

    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: AppTheme.accentColor),
            const SizedBox(height: 20),
            Text("Verifying Identity...", style: TextStyle(color: textColor, fontSize: 18)),
          ],
        ),
      );
    }

    final bool isMatch = _result == "MATCH";
    final Color color = isMatch ? Colors.greenAccent : Colors.redAccent;
    final IconData icon = isMatch ? Icons.check_circle_outline : Icons.error_outline;
    
    // Adjust success/error colors for light mode to be more visible if needed
    // But Green/Red accent usually work on white too, maybe slightly darker for text
    final Color statusColor = isMatch 
        ? (isDark ? Colors.greenAccent : Colors.green) 
        : (isDark ? Colors.redAccent : Colors.red);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: GlassContainer(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  shape: BoxShape.circle,
                  border: Border.all(color: statusColor.withOpacity(0.5), width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: statusColor.withOpacity(0.3),
                      blurRadius: 20,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: Icon(icon, size: 80, color: statusColor),
              ),
              const SizedBox(height: 30),
              Text(
                isMatch ? "Verification Successful" : "Verification Failed",
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: statusColor,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              if (isMatch) ...[
                _buildResultRow("Name", _name ?? "Unknown", textColor, subTextColor),
                _buildResultRow("Staff ID", _staffId ?? "Unknown", textColor, subTextColor),
                _buildResultRow("Confidence", "${((_similarity ?? 0) * 100).toStringAsFixed(1)}%", textColor, subTextColor),
              ] else ...[
                Text(
                  "Face not recognized. Please try again.",
                  style: TextStyle(color: subTextColor, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
                if (_similarity != null)
                   Padding(
                     padding: const EdgeInsets.only(top: 10),
                     child: Text(
                       "Similarity: ${((_similarity ?? 0) * 100).toStringAsFixed(1)}%",
                       style: TextStyle(color: subTextColor.withOpacity(0.5), fontSize: 12),
                     ),
                   ),
              ],
              const SizedBox(height: 40),
              GestureDetector(
                onTap: _reset,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    gradient: isMatch 
                        ? LinearGradient(colors: [Colors.green.shade400, Colors.green.shade700])
                        : LinearGradient(colors: [Colors.red.shade400, Colors.red.shade700]),
                    borderRadius: BorderRadius.circular(15),
                    boxShadow: [
                      BoxShadow(
                        color: statusColor.withOpacity(0.4),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      isMatch ? "Done" : "Try Again",
                      style: const TextStyle(
                        fontSize: 18, 
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResultRow(String label, String value, Color textColor, Color subTextColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: subTextColor, fontSize: 16)),
          Text(value, style: TextStyle(color: textColor, fontSize: 18, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
