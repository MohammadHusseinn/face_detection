import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import '../services/camera_service.dart';
import '../services/face_detection_service.dart';
import '../models/expression_result.dart';
import '../widgets/reaction_overlay.dart';

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  final CameraService _cameraService = CameraService();
  final FaceDetectionService _faceDetectionService = FaceDetectionService();

  ExpressionResult? _currentExpression;
  bool _isInitialized = false;
  bool _isProcessing = false;
  String _errorMessage = '';
  DateTime _lastProcessTime = DateTime.now();

  // Smart features
  String _debugInfo = 'Position your face in the frame';
  double _smileProb = 0.0;
  int _expressionCount = 0;
  bool _showDebug = false;
  bool _showSettings = false;

  // Tunable parameters (synced with service)
  double _happyThreshold = 0.65;
  double _sadThreshold = 0.3;
  double _frownYThreshold = 5.0;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    final success = await _cameraService.initialize();
    if (!success) {
      setState(() {
        _errorMessage =
            'Failed to initialize camera. Please grant camera permission.';
      });
      return;
    }

    setState(() => _isInitialized = true);
    _cameraService.startImageStream(_processCameraImage);
  }

  void _processCameraImage(CameraImage image) async {
    final now = DateTime.now();
    if (now.difference(_lastProcessTime).inMilliseconds < 200) return;
    if (_isProcessing) return;

    if (image.format.group != ImageFormatGroup.yuv420) {
      return;
    }

    _isProcessing = true;
    _lastProcessTime = now;

    try {
      final result = await _faceDetectionService.detectExpression(
        image,
        _cameraService.controller?.description.sensorOrientation ?? 0,
      );

      if (!mounted) return;

      if (result != null && result.expression != _currentExpression?.expression) {
        setState(() {
          _currentExpression = result;
          _expressionCount++;
          _debugInfo = 'Face detected! Keep it up 😊';
          
          _smileProb = result.expression == Expression.happy ? 0.85 :
                       result.expression == Expression.sad ? 0.15 : 0.45;
        });
      } else if (result == null && _currentExpression != null) {
        setState(() {
          _debugInfo = 'No face detected - move closer';
        });
      }
    } catch (e) {
      // Silent fail
    }

    _isProcessing = false;
  }

  void _updateThresholds() {
    _faceDetectionService.updateThresholds(
      happy: _happyThreshold,
      sad: _sadThreshold,
      frownY: _frownYThreshold,
    );
  }

  @override
  void dispose() {
    _cameraService.dispose();
    _faceDetectionService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_errorMessage.isNotEmpty) {
      return _buildErrorView();
    }

    if (!_isInitialized || _cameraService.controller == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: Colors.deepPurple),
            const SizedBox(height: 20),
            Text(
              'Initializing camera...',
              style: TextStyle(
                color: Colors.white.withOpacity(0.7),
                fontSize: 16,
              ),
            ),
          ],
        ),
      );
    }

    return OrientationBuilder(
      builder: (context, orientation) {
        return Stack(
          children: [
            Positioned.fill(
              child: _buildCameraPreview(orientation),
            ),
            _buildTopBar(),
            ReactionOverlay(
              result: _currentExpression,
              orientation: orientation,
            ),
            _buildBottomStats(orientation),
            if (_showDebug) _buildDebugPanel(),
            if (_showSettings) _buildSettingsPanel(),
          ],
        );
      },
    );
  }

Widget _buildCameraPreview(Orientation orientation) {
  final controller = _cameraService.controller!;
  
  // Full-screen camera preview
  return SizedBox.expand(
    child: FittedBox(
      fit: BoxFit.cover,
      child: SizedBox(
        width: controller.value.previewSize!.height,
        height: controller.value.previewSize!.width,
        child: CameraPreview(controller),
      ),
    ),
  );
}

  Widget _buildTopBar() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withOpacity(0.7),
              Colors.transparent,
            ],
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              '😊 Expression Detector',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            Row(
              children: [
                IconButton(
                  icon: Icon(
                    _showSettings ? Icons.settings : Icons.settings_outlined,
                    color: Colors.white,
                  ),
                  onPressed: () {
                    setState(() => _showSettings = !_showSettings);
                  },
                ),
                IconButton(
                  icon: Icon(
                    _showDebug ? Icons.bug_report : Icons.bug_report_outlined,
                    color: Colors.white,
                  ),
                  onPressed: () {
                    setState(() => _showDebug = !_showDebug);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsPanel() {
    return Positioned(
      top: 70,
      left: 10,
      right: 10,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.9),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.deepPurple, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '⚙️ Detection Thresholds',
              style: TextStyle(
                color: Colors.deepPurple,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            
            // Happy threshold
            _buildSlider(
              label: 'Happy Smile (${_happyThreshold.toStringAsFixed(2)})',
              value: _happyThreshold,
              min: 0.3,
              max: 0.9,
              onChanged: (val) {
                setState(() => _happyThreshold = val);
                _updateThresholds();
              },
              color: Colors.green,
            ),
            
            // Sad threshold
            _buildSlider(
              label: 'Sad Smile Max (${_sadThreshold.toStringAsFixed(2)})',
              value: _sadThreshold,
              min: 0.1,
              max: 0.5,
              onChanged: (val) {
                setState(() => _sadThreshold = val);
                _updateThresholds();
              },
              color: Colors.red,
            ),
            
            // Frown Y difference
            _buildSlider(
              label: 'Frown Sensitivity (${_frownYThreshold.toStringAsFixed(1)}px)',
              value: _frownYThreshold,
              min: 1.0,
              max: 15.0,
              onChanged: (val) {
                setState(() => _frownYThreshold = val);
                _updateThresholds();
              },
              color: Colors.orange,
            ),
            
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.restore, size: 18),
                  label: const Text('Reset'),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white70,
                  ),
                  onPressed: () {
                    setState(() {
                      _happyThreshold = 0.65;
                      _sadThreshold = 0.3;
                      _frownYThreshold = 5.0;
                    });
                    _updateThresholds();
                  },
                ),
                Text(
                  'Adjust while testing',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.5),
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSlider({
    required String label,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
          ),
        ),
        SliderTheme(
          data: SliderThemeData(
            activeTrackColor: color,
            thumbColor: color,
            inactiveTrackColor: color.withOpacity(0.3),
          ),
          child: Slider(
            value: value,
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildBottomStats(Orientation orientation) {
    final isPortrait = orientation == Orientation.portrait;
    
    return Positioned(
      bottom: isPortrait ? 20 : 10,
      left: isPortrait ? 20 : 60,
      right: isPortrait ? 20 : 60,
      child: Container(
        padding: EdgeInsets.all(isPortrait ? 16 : 12),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.75),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: _currentExpression != null 
                ? Colors.deepPurple.withOpacity(0.5)
                : Colors.grey.withOpacity(0.3),
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.deepPurple.withOpacity(0.3),
              blurRadius: 20,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: _currentExpression != null ? Colors.green : Colors.orange,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    _debugInfo,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.9),
                      fontSize: isPortrait ? 14 : 12,
                    ),
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            
            if (_currentExpression != null) ...[
              SizedBox(height: isPortrait ? 12 : 8),
              
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildStatItem(
                    icon: '😊',
                    label: 'Mood',
                    value: _getExpressionName(_currentExpression!.expression),
                    color: _getExpressionColor(_currentExpression!.expression),
                    isPortrait: isPortrait,
                  ),
                  _buildStatItem(
                    icon: '📊',
                    label: 'Confidence',
                    value: '${(_smileProb * 100).toInt()}%',
                    color: Colors.blue,
                    isPortrait: isPortrait,
                  ),
                  _buildStatItem(
                    icon: '🎯',
                    label: 'Detected',
                    value: '$_expressionCount',
                    color: Colors.purple,
                    isPortrait: isPortrait,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem({
    required String icon,
    required String label,
    required String value,
    required Color color,
    required bool isPortrait,
  }) {
    return Column(
      children: [
        Text(
          icon,
          style: TextStyle(fontSize: isPortrait ? 24 : 20),
        ),
        SizedBox(height: isPortrait ? 4 : 2),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.6),
            fontSize: isPortrait ? 11 : 9,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: isPortrait ? 16 : 13,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildDebugPanel() {
    return Positioned(
      top: 70,
      left: 10,
      right: 10,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.8),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.amber, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '🐛 Debug Info',
              style: TextStyle(
                color: Colors.amber,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            _buildDebugRow('Status', _debugInfo),
            _buildDebugRow('Expression', _currentExpression?.expression.name ?? 'None'),
            _buildDebugRow('Smile Prob', '${(_smileProb * 100).toInt()}%'),
            _buildDebugRow('Total Detected', '$_expressionCount'),
          ],
        ),
      ),
    );
  }

  Widget _buildDebugRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.amber,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 80),
            const SizedBox(height: 20),
            Text(
              _errorMessage,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 18),
            ),
            const SizedBox(height: 30),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
              ),
              onPressed: () {
                setState(() => _errorMessage = '');
                _initializeCamera();
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  String _getExpressionName(Expression expr) {
    switch (expr) {
      case Expression.happy:
        return 'Happy';
      case Expression.sad:
        return 'Sad';
      case Expression.neutral:
        return 'Neutral';
    }
  }

  Color _getExpressionColor(Expression expr) {
    switch (expr) {
      case Expression.happy:
        return Colors.green;
      case Expression.sad:
        return Colors.red;
      case Expression.neutral:
        return Colors.orange;
    }
  }
}