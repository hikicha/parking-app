import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/storage/token_storage.dart';

class ShSlotPage extends StatefulWidget {
  final int floorId;
  final String floorNumber;

  const ShSlotPage({super.key, required this.floorId, required this.floorNumber});

  @override
  State<ShSlotPage> createState() => _ShSlotPageState();
}

class _ShSlotPageState extends State<ShSlotPage> {
  final _dio = ApiClient.create();
  List<dynamic> _slots = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; });
    try {
      final res = await _dio.get('/sh/floors/${widget.floorId}/slots');
      setState(() { _slots = res.data; _loading = false; });
    } catch (_) {
      setState(() { _loading = false; });
    }
  }

  Future<void> _flagSlot(int slotId, String slotCode) async {
    final ctrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Flag Slot $slotCode'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'Vehicle Number', hintText: 'e.g. KA01AB1234'),
          textCapitalization: TextCapitalization.characters,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            onPressed: () => Navigator.pop(context, ctrl.text.trim()),
            child: const Text('Flag'),
          ),
        ],
      ),
    );
    if (result != null && result.isNotEmpty) {
      await _dio.post('/sh/slots/$slotId/flag', data: {'vehicle_number': result});
      _load();
    }
  }

  Future<void> _editFlag(int slotId, String slotCode, String current) async {
    final ctrl = TextEditingController(text: current);
    final result = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Edit Flag: $slotCode'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'Vehicle Number'),
          textCapitalization: TextCapitalization.characters,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            onPressed: () async {
              await _dio.delete('/sh/slots/$slotId/flag');
              Navigator.pop(context, '__removed__');
            },
            child: const Text('Undo Flag'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, ctrl.text.trim()),
            child: const Text('Update'),
          ),
        ],
      ),
    );
    if (result == '__removed__') {
      _load();
    } else if (result != null && result.isNotEmpty) {
      await _dio.put('/sh/slots/$slotId/flag', data: {'vehicle_number': result});
      _load();
    }
  }

  Color _cardColor(String state) {
    switch (state) {
      case 'free': return Colors.green.shade50;
      case 'checked_in': return Colors.blue.shade50;
      case 'unregistered_parking': return Colors.orange.shade100;
      default: return Colors.grey.shade100;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Floor ${widget.floorNumber}'),
        leading: BackButton(onPressed: () => context.go('/sh/floors')),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFFf093fb), Color(0xFFf5576c)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
          ),
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _load),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await TokenStorage.clearToken();
              if (context.mounted) context.go('/login');
            },
          ),
        ],
      ),
      body: _loading
        ? const Center(child: CircularProgressIndicator())
        : Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _legend(Colors.green.shade200, 'Free'),
                    _legend(Colors.blue.shade200, 'Checked In'),
                    _legend(Colors.orange.shade300, 'Flagged'),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text('Tap a FREE slot to flag an unregistered vehicle.',
                  style: TextStyle(color: Colors.grey, fontSize: 12)),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 1.1,
                  ),
                  itemCount: _slots.length,
                  itemBuilder: (_, i) {
                    final slot = _slots[i];
                    final isFlagged = slot['state'] == 'unregistered_parking';
                    final isCheckedIn = slot['state'] == 'checked_in';
                    return GestureDetector(
                      onTap: () {
                        if (isFlagged) {
                          _editFlag(slot['id'], slot['slot_code'], slot['flagged_vehicle'] ?? '');
                        } else if (!isCheckedIn) {
                          _flagSlot(slot['id'], slot['slot_code']);
                        }
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: _cardColor(slot['state']),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isFlagged ? Colors.orange : Colors.transparent, width: 2),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (isFlagged) const Icon(Icons.warning, color: Colors.orange, size: 18),
                            Text(slot['slot_code'],
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            if (isFlagged)
                              Text(slot['flagged_vehicle'] ?? '',
                                style: const TextStyle(fontSize: 9, color: Colors.orange),
                                overflow: TextOverflow.ellipsis),
                            if (isCheckedIn)
                              const Text('In', style: TextStyle(fontSize: 10, color: Colors.blue)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
    );
  }

  Widget _legend(Color color, String label) {
    return Row(children: [
      Container(width: 14, height: 14, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
      const SizedBox(width: 4),
      Text(label, style: const TextStyle(fontSize: 11)),
    ]);
  }
}
