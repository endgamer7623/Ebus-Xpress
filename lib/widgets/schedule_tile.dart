import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class ScheduleTile extends StatelessWidget {
  final String time;
  final int index;
  final bool isNextDeparture;

  const ScheduleTile({
    super.key,
    required this.time,
    required this.index,
    this.isNextDeparture = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isNextDeparture
            ? AppTheme.primary.withValues(alpha: 0.08)
            : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isNextDeparture ? AppTheme.primary : AppTheme.divider,
          width: isNextDeparture ? 1.5 : 1,
        ),
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: isNextDeparture
                ? AppTheme.primary
                : AppTheme.primary.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              '${index + 1}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color:
                    isNextDeparture ? Colors.white : AppTheme.primary,
              ),
            ),
          ),
        ),
        title: Text(
          time,
          style: TextStyle(
            fontSize: 16,
            fontWeight:
                isNextDeparture ? FontWeight.w700 : FontWeight.w500,
            color: isNextDeparture ? AppTheme.primary : AppTheme.textPrimary,
          ),
        ),
        trailing: isNextDeparture
            ? Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.primary,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'Next',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              )
            : const Icon(
                Icons.access_time_rounded,
                size: 16,
                color: AppTheme.textSecondary,
              ),
      ),
    );
  }
}

class ShimmerScheduleTile extends StatefulWidget {
  const ShimmerScheduleTile({super.key});

  @override
  State<ShimmerScheduleTile> createState() => _ShimmerScheduleTileState();
}

class _ShimmerScheduleTileState extends State<ShimmerScheduleTile>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, _) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        height: 60,
        decoration: BoxDecoration(
          color: Color.lerp(
            Colors.grey.shade200,
            Colors.grey.shade100,
            _anim.value,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}
