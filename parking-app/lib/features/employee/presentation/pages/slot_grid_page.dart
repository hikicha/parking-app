import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/widgets/slot_card.dart';

class SlotGridPage extends StatefulWidget {
  final int floorId;
  final String floorNumber;

  const SlotGridPage({super.key, required this.floorId, required this.floorNumber});

  @override
  State<SlotGridPage> createState() => _SlotGridPageState();
}

class _SlotGridPageState extends State<SlotGridPage> {
  final _dio = ApiClient.create();
  final _storage = const FlutterSecureStorage();
  List<dynamic> _slots = [];
  Set<int> _favourites = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadFavourites().then((_) => _load());
  }

  Future<void> _loadFavourites() async {
    final raw = await _storage.read(key: 'fav_slots_${widget.floorId}');
    if (raw != null) {
      final list = (jsonDecode(raw) as List).cast<int>();
      setState(() { _favourites = list.toSet(); });
    }
  }

  Future<void> _saveFavourites() async {
    await _storage.write(
      key: 'fav_slots_${widget.floorId}',
      value: jsonEncode(_favourites.toList()),
    );
  }

  void _toggleFavourite(int slotId, String slotCode) {
    setState(() {
      if (_favourites.contains(slotId)) {
        _favourites.remove(slotId);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$slotCode removed from favourites'),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            duration: const Duration(seconds: 2),
          ),
        );
      } else {
        _favourites.add(slotId);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(children: [
              const Icon(Icons.favorite_rounded, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Text('$slotCode added to favourites'),
            ]),
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFF667EEA),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    });
    _saveFavourites();
  }

  Future<void> _load() async {
    setState(() { _loading = true; });
    try {
      final res = await _dio.get('/floors/${widget.floorId}/slots');
      setState(() { _slots = res.data; _loading = false; });
    } catch (_) {
      setState(() { _loading = false; });
    }
  }

  Future<void> _checkin(int slotId) async {
    try {
      await _dio.post('/slots/$slotId/checkin');
      _load();
    } on DioException catch (e) {
      final msg = e.response?.data['error'] ?? 'Check-in failed';
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(msg),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ));
      }
      _load();
    }
  }

  Future<void> _uncheck(int slotId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Release Slot'),
        content: const Text('Release your parking slot?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Release')),
        ],
      ),
    );
    if (confirm == true) {
      await _dio.delete('/slots/$slotId/checkin');
      _load();
    }
  }

  SlotState _stateFrom(String state, bool isMySlot) {
    if (state == 'free') return SlotState.free;
    if (state == 'checked_in') return SlotState.checkedIn;
    return SlotState.unavailable;
  }

  List<dynamic> get _favouriteSlots =>
    _slots.where((s) => _favourites.contains(s['id'] as int)).toList();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Floor ${widget.floorNumber}'),
        leading: BackButton(onPressed: () => context.go('/employee/floors')),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
          ),
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _load),
        ],
      ),
      body: _loading
        ? const Center(child: CircularProgressIndicator())
        : Column(
            children: [
              // Legend
              Container(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 2))],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _legendDot(const Color(0xFF11998E), 'Free'),
                    _legendDot(const Color(0xFF667EEA), 'Mine'),
                    _legendDot(const Color(0xFFFF5252), 'Taken'),
                    _legendDot(const Color(0xFFBDBDBD), 'N/A'),
                  ],
                ),
              ),

              const Padding(
                padding: EdgeInsets.only(top: 8, left: 16, right: 16),
                child: Row(children: [
                  Icon(Icons.info_outline_rounded, size: 13, color: Colors.grey),
                  SizedBox(width: 4),
                  Text('Long-press any slot to save as favourite',
                    style: TextStyle(fontSize: 11, color: Colors.grey)),
                ]),
              ),

              // Favourites row
              if (_favouriteSlots.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Row(children: [
                    const Icon(Icons.favorite_rounded, size: 16, color: Color(0xFF667EEA)),
                    const SizedBox(width: 6),
                    const Text('My Favourites',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF667EEA))),
                  ]),
                ),
                SizedBox(
                  height: 90,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: _favouriteSlots.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (_, i) {
                      final slot = _favouriteSlots[i];
                      final isMySlot = slot['checked_in_by_me'] != null;
                      final state = _stateFrom(slot['state'], isMySlot);
                      return SizedBox(
                        width: 80,
                        child: SlotCard(
                          slotCode: slot['slot_code'],
                          state: state,
                          isMySlot: isMySlot,
                          isFavourite: true,
                          onTap: () => isMySlot ? _uncheck(slot['id']) : _checkin(slot['id']),
                          onLongPress: () => _toggleFavourite(slot['id'], slot['slot_code']),
                        ),
                      );
                    },
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Divider(),
                ),
              ],

              // Full slot grid
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.0,
                  ),
                  itemCount: _slots.length,
                  itemBuilder: (_, i) {
                    final slot = _slots[i];
                    final isMySlot = slot['checked_in_by_me'] != null;
                    final state = _stateFrom(slot['state'], isMySlot);
                    final isFav = _favourites.contains(slot['id'] as int);
                    return SlotCard(
                      slotCode: slot['slot_code'],
                      state: state,
                      isMySlot: isMySlot,
                      isFavourite: isFav,
                      onTap: () => isMySlot ? _uncheck(slot['id']) : _checkin(slot['id']),
                      onLongPress: () => _toggleFavourite(slot['id'], slot['slot_code']),
                    );
                  },
                ),
              ),
            ],
          ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(children: [
      Container(
        width: 10, height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 5),
      Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
    ]);
  }
}
