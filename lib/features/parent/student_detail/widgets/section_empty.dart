import 'package:flutter/material.dart';

import '../../../../core/design/layout.dart';
import '../../../../core/design/surfaces.dart';
import '../../../../core/design/tokens.dart';

class SectionEmpty extends StatelessWidget {
  const SectionEmpty({super.key, required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        children: [
          ToneIcon(icon: icon, tone: context.tokens.neutral, size: 52),
          const SizedBox(height: 10),
          MutedText(label),
        ],
      ),
    );
  }
}
