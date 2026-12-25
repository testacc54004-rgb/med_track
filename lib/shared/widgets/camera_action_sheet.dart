import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

enum CameraAction { barcode, bill, voice, manual }

Future<CameraAction?> showCameraActionSheet(BuildContext context) {
  return showModalBottomSheet<CameraAction>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Add using camera or voice',
            style: Theme.of(ctx)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'Processed on-device only. Photos are deleted immediately.',
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(ctx).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _Tile(
                  icon: Icons.qr_code_scanner,
                  title: 'Barcode',
                  gradient: AppColors.primaryGradient,
                  onTap: () => Navigator.pop(ctx, CameraAction.barcode),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Tile(
                  icon: Icons.receipt_long,
                  title: 'Scan Bill',
                  gradient: AppColors.blueGradient,
                  onTap: () => Navigator.pop(ctx, CameraAction.bill),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _Tile(
                  icon: Icons.mic,
                  title: 'Voice',
                  gradient: AppColors.warmGradient,
                  onTap: () => Navigator.pop(ctx, CameraAction.voice),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Tile(
                  icon: Icons.edit_outlined,
                  title: 'Manual',
                  gradient: AppColors.roseGradient,
                  onTap: () => Navigator.pop(ctx, CameraAction.manual),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.title,
    required this.gradient,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final Gradient gradient;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Ink(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 10),
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.white, size: 26),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}