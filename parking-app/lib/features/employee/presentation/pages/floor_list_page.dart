import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/storage/token_storage.dart';

class FloorListPage extends StatefulWidget {
  const FloorListPage({super.key});

  @override
  State<FloorListPage> createState() => _FloorListPageState();
}

class _FloorListPageState extends State<FloorListPage> {
  final _dio = ApiClient.create();
  List<dynamic> _floors = [];
  bool _loading = true;
  String _userName = '';

  Map<String, dynamic>? _activeCheckin;
  List<dynamic> _recentSlots = [];
  bool _statusLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
    _loadStatus();
  }

  Future<void> _load() async {
    _userName = await TokenStorage.getName() ?? '';
    try {
      final res = await _dio.get('/floors');
      setState(() { _floors = res.data; _loading = false; });
    } catch (_) {
      setState(() { _loading = false; });
    }
  }

  Future<void> _loadStatus() async {
    setState(() { _statusLoading = true; });
    try {
      final res = await _dio.get('/me/parking-status');
      setState(() {
        _activeCheckin = res.data['active_checkin'];
        _recentSlots = res.data['recent_slots'] ?? [];
        _statusLoading = false;
      });
    } catch (_) {
      setState(() { _statusLoading = false; });
    }
  }

  Future<void> _checkout() async {
    final slotId = _activeCheckin!['slot_id'];
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Check Out'),
        content: Text('Release slot ${_activeCheckin!['slot_code']} on Floor ${_activeCheckin!['floor_number']}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Check Out')),
        ],
      ),
    );
    if (confirm == true) {
      await _dio.delete('/slots/$slotId/checkin');
      _loadStatus();
    }
  }

  Future<void> _quickCheckin(dynamic slot) async {
    try {
      await _dio.post('/slots/${slot['slot_id']}/checkin');
      _loadStatus();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Checked into ${slot['slot_code']} · Floor ${slot['floor_number']}'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF11998E),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('Check-in failed'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ));
      }
    }
  }

  Future<void> _logout() async {
    await TokenStorage.clearToken();
    if (mounted) context.go('/login');
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 170,
            pinned: true,
            automaticallyImplyLeading: false,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 72, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_greeting(),
                          style: TextStyle(color: Colors.white.withOpacity(0.82), fontSize: 14)),
                        const SizedBox(height: 4),
                        Text(_userName,
                          style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        Text('Where do you want to park today?',
                          style: TextStyle(color: Colors.white.withOpacity(0.72), fontSize: 13)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            actions: [
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, color: Colors.white),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                onSelected: (val) async {
                  if (val == 'logout') _logout();
                  if (val == 'vehicle') {
                    final ctrl = TextEditingController();
                    await showDialog(
                      context: context,
                      builder: (_) => AlertDialog(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                        title: const Text('Update Vehicle ID'),
                        content: TextField(
                          controller: ctrl,
                          decoration: const InputDecoration(labelText: 'e.g. KA01AB1234'),
                        ),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                          ElevatedButton(
                            onPressed: () async {
                              final dio = ApiClient.create();
                              await dio.put('/me/vehicle', data: {'vehicle_id': ctrl.text.trim()});
                              if (context.mounted) Navigator.pop(context);
                            },
                            child: const Text('Save'),
                          ),
                        ],
                      ),
                    );
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'vehicle',
                    child: Row(children: [
                      Icon(Icons.directions_car_outlined, size: 20),
                      SizedBox(width: 10),
                      Text('Update Vehicle ID'),
                    ])),
                  const PopupMenuItem(value: 'logout',
                    child: Row(children: [
                      Icon(Icons.logout, size: 20, color: Colors.red),
                      SizedBox(width: 10),
                      Text('Logout', style: TextStyle(color: Colors.red)),
                    ])),
                ],
              ),
            ],
          ),

          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: _statusLoading
                ? const SizedBox(
                    height: 72,
                    child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : _activeCheckin != null
                  ? _ActiveCheckinCard(
                      slotCode: _activeCheckin!['slot_code'],
                      floorNumber: _activeCheckin!['floor_number'].toString(),
                      onCheckout: _checkout,
                    )
                  : _recentSlots.isNotEmpty
                    ? _RecentSlotsSection(
                        slots: _recentSlots,
                        onTap: _quickCheckin,
                      )
                    : const SizedBox.shrink(),
            ),
          ),

          // Divider + floor grid
          SliverToBoxAdapter(
            child: _loading
              ? const Padding(
                  padding: EdgeInsets.only(top: 60),
                  child: Center(child: CircularProgressIndicator()))
              : Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!_statusLoading && (_activeCheckin != null || _recentSlots.isNotEmpty))
                        const Padding(
                          padding: EdgeInsets.only(bottom: 16),
                          child: Divider(),
                        ),
                      Text('Available Floors',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600,
                          color: Colors.grey.shade600)),
                      const SizedBox(height: 14),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2, crossAxisSpacing: 14, mainAxisSpacing: 14,
                          childAspectRatio: 1.05,
                        ),
                        itemCount: _floors.length,
                        itemBuilder: (_, i) {
                          final floor = _floors[i];
                          return _FloorCard(
                            floorNumber: floor['floor_number'].toString(),
                            index: i,
                            onTap: () => context.push(
                              '/employee/floors/${floor['id']}/slots?floor=${floor['floor_number']}'),
                          );
                        },
                      ),
                    ],
                  ),
                ),
          ),
        ],
      ),
    );
  }
}

// ── Active Check-in Card ──────────────────────────────────────────────────────

class _ActiveCheckinCard extends StatelessWidget {
  final String slotCode;
  final String floorNumber;
  final VoidCallback onCheckout;

  const _ActiveCheckinCard({
    required this.slotCode,
    required this.floorNumber,
    required this.onCheckout,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(color: const Color(0xFF667EEA).withOpacity(0.35),
            blurRadius: 14, offset: const Offset(0, 6)),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48, height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.directions_car_rounded, color: Colors.white, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Currently Parked',
                  style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 12)),
                const SizedBox(height: 2),
                Text('$slotCode · Floor $floorNumber',
                  style: const TextStyle(color: Colors.white, fontSize: 18,
                    fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: onCheckout,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF667EEA),
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              minimumSize: Size.zero,
            ),
            child: const Text('Check Out'),
          ),
        ],
      ),
    );
  }
}

// ── Recent Slots Section ──────────────────────────────────────────────────────

class _RecentSlotsSection extends StatelessWidget {
  final List<dynamic> slots;
  final Function(dynamic) onTap;

  const _RecentSlotsSection({required this.slots, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          const Icon(Icons.history_rounded, size: 16, color: Color(0xFF667EEA)),
          const SizedBox(width: 6),
          const Text('Recently Parked',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600,
              color: Color(0xFF667EEA))),
        ]),
        const SizedBox(height: 10),
        Row(
          children: slots.map((slot) => Padding(
            padding: const EdgeInsets.only(right: 10),
            child: _RecentSlotChip(slot: slot, onTap: () => onTap(slot)),
          )).toList(),
        ),
      ],
    );
  }
}

class _RecentSlotChip extends StatelessWidget {
  final dynamic slot;
  final VoidCallback onTap;

  const _RecentSlotChip({required this.slot, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF667EEA).withOpacity(0.3)),
          boxShadow: [
            BoxShadow(color: const Color(0xFF667EEA).withOpacity(0.1),
              blurRadius: 8, offset: const Offset(0, 3)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.local_parking_rounded, color: Color(0xFF667EEA), size: 22),
            const SizedBox(height: 4),
            Text(slot['slot_code'],
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15,
                color: Color(0xFF1A1A2E))),
            Text('Floor ${slot['floor_number']}',
              style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
          ],
        ),
      ),
    );
  }
}

// ── Floor Card ────────────────────────────────────────────────────────────────

class _FloorCard extends StatelessWidget {
  final String floorNumber;
  final int index;
  final VoidCallback onTap;

  const _FloorCard({required this.floorNumber, required this.index, required this.onTap});

  static const _gradients = [
    [Color(0xFF667EEA), Color(0xFF764BA2)],
    [Color(0xFF11998E), Color(0xFF38EF7D)],
    [Color(0xFFF093FB), Color(0xFFF5576C)],
    [Color(0xFF4facfe), Color(0xFF00f2fe)],
    [Color(0xFFf6d365), Color(0xFFfda085)],
    [Color(0xFF89f7fe), Color(0xFF66a6ff)],
  ];

  @override
  Widget build(BuildContext context) {
    final grad = _gradients[index % _gradients.length];
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(color: grad[0].withOpacity(0.25), blurRadius: 16, offset: const Offset(0, 6)),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 58, height: 58,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: grad,
                  begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(Icons.layers_rounded, color: Colors.white, size: 30),
            ),
            const SizedBox(height: 12),
            Text('Floor $floorNumber',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17,
                color: Color(0xFF1A1A2E))),
            const SizedBox(height: 4),
            Text('Tap to view slots',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade400)),
          ],
        ),
      ),
    );
  }
}
