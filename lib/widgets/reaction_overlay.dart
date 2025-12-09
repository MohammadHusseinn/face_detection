import 'package:flutter/material.dart';
import '../models/expression_result.dart';

class ReactionOverlay extends StatefulWidget {
  final ExpressionResult? result;
  final Orientation orientation;

  const ReactionOverlay({
    super.key,
    this.result,
    required this.orientation,
  });

  @override
  State<ReactionOverlay> createState() => _ReactionOverlayState();
}

class _ReactionOverlayState extends State<ReactionOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
    );

    _opacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeIn),
    );
  }

  @override
  void didUpdateWidget(ReactionOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Only animate if expression actually changed (not just null/result changes)
    if (widget.result != null && 
        oldWidget.result != null &&
        widget.result!.expression != oldWidget.result!.expression) {
      _controller.forward(from: 0);
    } else if (widget.result != null && oldWidget.result == null) {
      // First time showing result
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.result == null) {
      return const SizedBox.shrink();
    }

    final isPortrait = widget.orientation == Orientation.portrait;
    final screenSize = MediaQuery.of(context).size;
    
    // Smaller, more compact sizes
    final emojiSize = isPortrait 
        ? screenSize.width * 0.08   // Reduced from 0.12
        : screenSize.height * 0.10;  // Reduced from 0.15
    
    final reactionSize = isPortrait 
        ? screenSize.width * 0.12    // Reduced from 0.18
        : screenSize.height * 0.15;  // Reduced from 0.22
    
    final fontSize = isPortrait ? 13.0 : 11.0;  // Reduced from 16/14

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Center(
          child: Opacity(
            opacity: _opacityAnimation.value,
            child: Transform.scale(
              scale: _scaleAnimation.value,
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isPortrait ? 16 : 12,
                  vertical: isPortrait ? 12 : 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.6),  // More transparent
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _getBorderColor(widget.result!.expression),
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _getBorderColor(widget.result!.expression)
                          .withOpacity(0.4),
                      blurRadius: 15,
                      spreadRadius: 3,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Detected expression emoji
                    Text(
                      widget.result!.emoji,
                      style: TextStyle(fontSize: emojiSize),
                    ),
                    SizedBox(height: isPortrait ? 10 : 8),
                    
                    // Reaction icon (main focus)
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _getBorderColor(widget.result!.expression)
                            .withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        widget.result!.reaction,
                        style: TextStyle(fontSize: reactionSize),
                      ),
                    ),
                    SizedBox(height: isPortrait ? 8 : 6),
                    
                    // Expression label
                    Text(
                      _getExpressionText(widget.result!.expression),
                      style: TextStyle(
                        fontSize: fontSize,
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Color _getBorderColor(Expression expression) {
    switch (expression) {
      case Expression.happy:
        return Colors.green;
      case Expression.sad:
        return Colors.red;
      case Expression.neutral:
        return Colors.blue;
    }
  }

  String _getExpressionText(Expression expression) {
    switch (expression) {
      case Expression.happy:
        return 'HAPPY!';
      case Expression.sad:
        return 'SAD';
      case Expression.neutral:
        return 'NEUTRAL';
    }
  }
}