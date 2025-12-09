// ignore_for_file: avoid_print

import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import '../models/expression_result.dart';
import '../utils/image_converter.dart';

class FaceDetectionService {
  late FaceDetector _faceDetector;
  bool _isProcessing = false;
  
  // Smart features: Expression history for smoothing
  final List<Expression> _expressionHistory = [];
  static const int historyLength = 5;

  // 🎯 TUNABLE PARAMETERS
  double smileThresholdHappy = 0.70;  // High threshold - only clear smiles
  double smileThresholdSad = 0.30;    // Not used for sad detection
  double frownYDifference = 5.0;      // Lower for testing - we'll tune this
  
  // Method to update thresholds dynamically
  void updateThresholds({
    double? happy,
    double? sad,
    double? frownY,
  }) {
    if (happy != null) smileThresholdHappy = happy;
    if (sad != null) smileThresholdSad = sad;
    if (frownY != null) frownYDifference = frownY;
    print('📊 Thresholds updated: Happy=$smileThresholdHappy, FrownY=$frownYDifference');
  }

  FaceDetectionService() {
    final options = FaceDetectorOptions(
      enableClassification: true,   // For smile detection
      enableTracking: true,
      enableContours: true,          // For mouth shape detection
      enableLandmarks: true,         // For mouth corners
      minFaceSize: 0.15,
      performanceMode: FaceDetectorMode.accurate,
    );
    _faceDetector = FaceDetector(options: options);
  }

  Future<ExpressionResult?> detectExpression(
    CameraImage image,
    int rotation,
  ) async {
    if (_isProcessing) return null;
    _isProcessing = true;

    try {
      final inputImage = _convertCameraImage(image, rotation);
      if (inputImage == null) {
        _isProcessing = false;
        return null;
      }

      final faces = await _faceDetector.processImage(inputImage);
      _isProcessing = false;

      if (faces.isEmpty) {
        _expressionHistory.clear();
        return null;
      }

      final face = faces.first;
      final expression = _analyzeExpression(face);
      
      // Smart smoothing: Add to history
      _expressionHistory.add(expression);
      if (_expressionHistory.length > historyLength) {
        _expressionHistory.removeAt(0);
      }
      
      // Get most common expression in recent history
      final smoothedExpression = _getSmoothedExpression();

      return ExpressionResult.fromExpression(smoothedExpression);
    } catch (e) {
      _isProcessing = false;
      print("❌ Error during face detection: $e");
      return null;
    }
  }

  Expression _analyzeExpression(Face face) {
    final smileProb = face.smilingProbability ?? 0.5;
    
    // Check for frown using mouth shape
    final frownData = _detectFrown(face);
    bool isFrowning = frownData['isFrowning'] as bool;
    double yDiff = frownData['yDifference'] as double;

    print('📊 SmileProb: ${smileProb.toStringAsFixed(3)}, Frown: $isFrowning, YDiff: ${yDiff.toStringAsFixed(1)}');

    // PRIORITY 1: HAPPY - Clear smile
    if (smileProb > smileThresholdHappy) {
      print('😊 HAPPY - Smile detected');
      return Expression.happy;
    }
    
    // PRIORITY 2: SAD - Either very low smile OR clear frown
    // Use low smile as backup if frown detection doesn't work
    if (smileProb < 0.20 || (isFrowning && yDiff > frownYDifference)) {
      print('😢 SAD - Low smile (${smileProb.toStringAsFixed(3)}) or frown detected');
      return Expression.sad;
    }
    
    // PRIORITY 3: NEUTRAL - DEFAULT for everything else
    print('😐 NEUTRAL - Normal face (SmileProb: ${smileProb.toStringAsFixed(3)})');
    return Expression.neutral;
  }

  Map<String, dynamic> _detectFrown(Face face) {
    // Try using landmarks first (more reliable)
    final leftMouth = face.landmarks[FaceLandmarkType.leftMouth];
    final rightMouth = face.landmarks[FaceLandmarkType.rightMouth];
    final bottomMouth = face.landmarks[FaceLandmarkType.bottomMouth];
    
    if (leftMouth != null && rightMouth != null && bottomMouth != null) {
      // Get positions
      final leftPos = leftMouth.position;
      final rightPos = rightMouth.position;
      final bottomPos = bottomMouth.position;
      
      // Calculate average corner Y position
      final avgCornerY = (leftPos.y + rightPos.y) / 2;
      
      // TEST BOTH DIRECTIONS to see which one works
      final yDiff1 = bottomPos.y - avgCornerY;  // Original
      final yDiff2 = avgCornerY - bottomPos.y;  // Inverted
      
      print('🔍 DEBUG Mouth:');
      print('   Left: ${leftPos.y.toStringAsFixed(1)}');
      print('   Right: ${rightPos.y.toStringAsFixed(1)}');
      print('   Bottom: ${bottomPos.y.toStringAsFixed(1)}');
      print('   AvgCorner: ${avgCornerY.toStringAsFixed(1)}');
      print('   Diff1 (bottom-corner): ${yDiff1.toStringAsFixed(1)}');
      print('   Diff2 (corner-bottom): ${yDiff2.toStringAsFixed(1)}');
      print('   Threshold: $frownYDifference');
      
      // Use absolute value and check which direction shows frown
      // For a frown, corners should be HIGHER than bottom (pointing down)
      // Try the inverted calculation
      final yDifference = avgCornerY - bottomPos.y;
      
      print('   Using Diff2: ${yDifference.toStringAsFixed(1)} > $frownYDifference ? ${yDifference > frownYDifference}');
      
      return {
        'isFrowning': yDifference > frownYDifference,
        'yDifference': yDifference
      };
    }
    
    // Fallback: Try contours
    final mouthBottom = face.contours[FaceContourType.lowerLipBottom];
    
    if (mouthBottom != null && mouthBottom.points.length >= 3) {
      final points = mouthBottom.points;
      
      // Get corner and center points
      final leftCorner = points.first;
      final rightCorner = points.last;
      final centerIndex = points.length ~/ 2;
      final center = points[centerIndex];
      
      // Calculate average corner Y
      final avgCornerY = (leftCorner.y + rightCorner.y) / 2;
      
      // Try inverted calculation
      final yDifference = avgCornerY - center.y;
      
      print('🔍 Contour - AvgCorner: ${avgCornerY.toStringAsFixed(1)}, Center: ${center.y.toStringAsFixed(1)}, Diff: ${yDifference.toStringAsFixed(1)}, Threshold: $frownYDifference');
      
      return {
        'isFrowning': yDifference > frownYDifference,
        'yDifference': yDifference
      };
    }
    
    // No mouth data found - default to NOT frowning (neutral)
    return {'isFrowning': false, 'yDifference': 0.0};
  }

  Expression _getSmoothedExpression() {
    if (_expressionHistory.isEmpty) return Expression.neutral;
    
    // Count occurrences
    final counts = <Expression, int>{};
    for (var expr in _expressionHistory) {
      counts[expr] = (counts[expr] ?? 0) + 1;
    }
    
    // Return most common
    return counts.entries.reduce((a, b) => a.value > b.value ? a : b).key;
  }

  InputImage? _convertCameraImage(CameraImage image, int rotation) {
    return ImageConverter.convertCameraImage(image, rotation);
  }

  void dispose() {
    _faceDetector.close();
  }
}