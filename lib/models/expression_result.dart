enum Expression {
  happy,
  sad,
  neutral,
}

class ExpressionResult {
  final Expression expression;
  final String emoji;
  final String reaction;

  ExpressionResult({
    required this.expression,
    required this.emoji,
    required this.reaction,
  });

  factory ExpressionResult.fromExpression(Expression exp) {
    switch (exp) {
      case Expression.happy:
        return ExpressionResult(
          expression: Expression.happy,
          emoji: '😊',
          reaction: '👍',
        );
      case Expression.sad:
        return ExpressionResult(
          expression: Expression.sad,
          emoji: '😢',
          reaction: '👎',
        );
      case Expression.neutral:
        return ExpressionResult(
          expression: Expression.neutral,
          emoji: '😐',
          reaction: '✌️',
        );
    }
  }
}