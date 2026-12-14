import 'package:flutter/material.dart';

class PasswordStrength extends StatelessWidget {
  final String password;

  const PasswordStrength({super.key, required this.password});

  int get _score {
    int score = 0;

    if (password.length >= 8) score++;
    if (password.length >= 12) score++;

    if (RegExp(r'[a-z]').hasMatch(password) &&
        RegExp(r'[A-Z]').hasMatch(password)) {
      score++;
    }

    if (RegExp(r'[0-9]').hasMatch(password)) {
      score++;
    }

    if (RegExp(r'[^a-zA-Z0-9\s]').hasMatch(password)) {
      score++;
    }

    return score;
  }

  @override
  Widget build(BuildContext context) {
    if (password.isEmpty) {
      return const SizedBox.shrink();
    }

    final score = _score;

    final color = score <= 2
        ? Colors.red
        : score == 3
        ? Colors.orange
        : Colors.green;

    final label = score <= 2
        ? 'Weak password'
        : score == 3
        ? 'Fair password'
        : score == 4
        ? 'Good password'
        : 'Strong password';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Row(
          children: List.generate(5, (index) {
            return Expanded(
              child: Container(
                height: 5,

                margin: const EdgeInsets.only(right: 4),

                decoration: BoxDecoration(
                  color: index < score
                      ? color
                      : Theme.of(context).colorScheme.outlineVariant,

                  borderRadius: BorderRadius.circular(100),
                ),
              ),
            );
          }),
        ),

        const SizedBox(height: 8),

        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),

        const SizedBox(height: 4),

        const Text(
          'Long, unique passwords are recommended.',
          style: TextStyle(fontSize: 12),
        ),
      ],
    );
  }
}
