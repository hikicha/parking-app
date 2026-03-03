import 'package:flutter/material.dart';

enum SlotState { free, checkedIn, unavailable }

class SlotCard extends StatelessWidget {
  final String slotCode;
  final SlotState state;
  final bool isMySlot;
  final bool isFavourite;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const SlotCard({
    super.key,
    required this.slotCode,
    required this.state,
    this.isMySlot = false,
    this.isFavourite = false,
    this.onTap,
    this.onLongPress,
  });

  List<Color> get _gradientColors {
    switch (state) {
      case SlotState.free:
        return [const Color(0xFF11998E), const Color(0xFF38EF7D)];
      case SlotState.checkedIn:
        return isMySlot
          ? [const Color(0xFF667EEA), const Color(0xFF764BA2)]
          : [const Color(0xFFFF5252), const Color(0xFFFF1744)];
      case SlotState.unavailable:
        return [const Color(0xFFBDBDBD), const Color(0xFF9E9E9E)];
    }
  }

  IconData get _icon {
    switch (state) {
      case SlotState.free: return Icons.local_parking_rounded;
      case SlotState.checkedIn: return isMySlot ? Icons.star_rounded : Icons.block_rounded;
      case SlotState.unavailable: return Icons.cancel_outlined;
    }
  }

  String get _label {
    switch (state) {
      case SlotState.free: return 'FREE';
      case SlotState.checkedIn: return isMySlot ? 'MINE' : 'TAKEN';
      case SlotState.unavailable: return 'N/A';
    }
  }

  @override
  Widget build(BuildContext context) {
    final canTap = state == SlotState.free || isMySlot;
    return GestureDetector(
      onTap: canTap ? onTap : null,
      onLongPress: onLongPress,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: _gradientColors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: _gradientColors[0].withOpacity(0.35),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(_icon, color: Colors.white.withOpacity(0.85), size: 22),
                  const SizedBox(height: 5),
                  Text(slotCode,
                    style: const TextStyle(
                      color: Colors.white, fontSize: 18,
                      fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.25),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(_label,
                      style: const TextStyle(
                        color: Colors.white, fontSize: 9,
                        fontWeight: FontWeight.w700, letterSpacing: 1.2)),
                  ),
                ],
              ),
            ),
            if (isFavourite)
              const Positioned(
                top: 6, right: 6,
                child: Icon(Icons.favorite_rounded, color: Colors.white, size: 14),
              ),
          ],
        ),
      ),
    );
  }
}
