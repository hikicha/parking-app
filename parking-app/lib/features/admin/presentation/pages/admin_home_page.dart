import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/storage/token_storage.dart';

class AdminHomePage extends StatefulWidget {
  const AdminHomePage({super.key});

  @override
  State<AdminHomePage> createState() => _AdminHomePageState();
}

class _AdminHomePageState extends State<AdminHomePage> {
  final _dio = ApiClient.create();
  List<dynamic> _pending = [];
  List<dynamic> _floors = [];
  List<dynamic> _unreg = [];
  bool _loading = true;
  String _name = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    _name = await TokenStorage.getName() ?? 'Admin';
    try {
      final results = await Future.wait([
        _dio.get('/admin/registrations'),
        _dio.get('/admin/floors'),
        _dio.get('/admin/unregistered-parking'),
      ]);
      setState(() {
        _pending = results[0].data;
        _floors = results[1].data;
        _unreg = results[2].data;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading data: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _approve(int empId, String empName) async {
    try {
      await _dio.post('/admin/registrations/$empId/approve');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$empName approved')));
      _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e'), backgroundColor: Colors.red));
    }
  }

  Future<void> _addFloor() async {
    final ctrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Add New Floor'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Floor number (e.g. 1, 2, B1)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(context, ctrl.text.trim()), child: const Text('Add')),
        ],
      ),
    );
    if (result != null && result.isNotEmpty) {
      await _dio.post('/admin/floors', data: {'floor_number': result});
      _load();
    }
  }

  Future<void> _addSlot(int floorId, String floorNumber) async {
    final ctrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Add Slot to Floor $floorNumber'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Slot code (e.g. A1, B3)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(context, ctrl.text.trim()), child: const Text('Add')),
        ],
      ),
    );
    if (result != null && result.isNotEmpty) {
      await _dio.post('/admin/floors/$floorId/slots', data: {'slot_code': result});
      _load();
    }
  }

  Future<void> _deleteSlot(int slotId, String slotCode) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Slot'),
        content: Text('Delete slot $slotCode? All employees will be notified.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await _dio.delete('/admin/slots/$slotId');
      _load();
    }
  }

  Future<void> _unmarkSlot(int id) async {
    await _dio.delete('/admin/unregistered-parking/$id');
    _load();
  }

  Future<void> _freeAll() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(children: [
          Icon(Icons.warning_amber_rounded, color: Colors.orange),
          SizedBox(width: 8),
          Text('Free All Slots'),
        ]),
        content: const Text(
          'This will release ALL check-ins and unregistered parking across every floor. This cannot be undone.\n\nContinue?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Free All'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await _dio.post('/admin/free-all');
      _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('All slots have been freed'),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ));
    }
  }

  Future<void> _checkoutSlot(int slotId, String slotCode) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Release Slot'),
        content: Text('Release slot $slotCode?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Release')),
        ],
      ),
    );
    if (confirm == true) {
      await _dio.delete('/admin/slots/$slotId/checkin');
    }
  }

  Future<void> _addServiceHelper() async {
    final phoneCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Add Service Helper'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name')),
          const SizedBox(height: 12),
          TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Phone Number'), keyboardType: TextInputType.phone),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(onPressed: () async {
            await _dio.post('/admin/service-helpers', data: {
              'name': nameCtrl.text.trim(),
              'phone_number': phoneCtrl.text.trim(),
            });
            if (mounted) Navigator.pop(context);
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Service helper added')));
          }, child: const Text('Add')),
        ],
      ),
    );
  }

  Future<void> _logout() async {
    await TokenStorage.clearToken();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Admin: $_name'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
          IconButton(icon: const Icon(Icons.logout), onPressed: _logout),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [

          // ── Free All Slots ─────────────────────────────────
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 20),
            child: OutlinedButton.icon(
              onPressed: _freeAll,
              icon: const Icon(Icons.layers_clear_rounded, color: Colors.red),
              label: const Text('Free All Slots', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.red),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),

          // ── Pending Registrations ──────────────────────────
          _section('Pending Registrations (${_pending.length})'),
          if (_pending.isEmpty)
            _empty('No pending registrations.')
          else
            ..._pending.map((emp) => Card(
              child: ListTile(
                title: Text(emp['name']),
                subtitle: Text('${emp['employee_code']} · ${emp['email']}'),
                trailing: SizedBox(
                  width: 90,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green, padding: EdgeInsets.zero),
                    onPressed: () => _approve(emp['id'], emp['name']),
                    child: const Text('Approve', style: TextStyle(fontSize: 12)),
                  ),
                ),
              ),
            )),

          const SizedBox(height: 24),

          // ── Slot Management ────────────────────────────────
          Row(children: [
            Expanded(child: _section('Slot Management')),
            TextButton.icon(onPressed: _addFloor, icon: const Icon(Icons.add), label: const Text('Add Floor')),
            TextButton.icon(onPressed: _addServiceHelper, icon: const Icon(Icons.person_add), label: const Text('Add Helper')),
          ]),

          if (_floors.isEmpty)
            _empty('No floors yet. Tap "Add Floor" to create one.')
          else
            ..._floors.map((floor) => _FloorSection(
              dio: _dio,
              floor: floor,
              onAddSlot: () => _addSlot(floor['id'], floor['floor_number']),
              onDeleteSlot: _deleteSlot,
              onCheckoutSlot: _checkoutSlot,
            )),

          const SizedBox(height: 24),

          // ── Unregistered Parking ───────────────────────────
          _section('Unregistered Parking Today (${_unreg.length})'),
          if (_unreg.isEmpty)
            _empty('None reported today.')
          else
            ..._unreg.map((r) => Card(
              color: Colors.orange.shade50,
              child: ListTile(
                leading: const Icon(Icons.warning_amber, color: Colors.orange),
                title: Text('Floor ${r['floor_number']} — Slot ${r['slot_code']}'),
                subtitle: Text('Vehicle: ${r['vehicle_number']}  ·  By: ${r['marked_by_name']}'),
                trailing: IconButton(
                  icon: const Icon(Icons.check_circle_outline, color: Colors.green),
                  tooltip: 'Unmark — slot becomes free',
                  onPressed: () => _unmarkSlot(r['id']),
                ),
              ),
            )),

          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
  );

  Widget _empty(String msg) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(msg, style: const TextStyle(color: Colors.grey)),
  );
}

// ── Floor section with slots ────────────────────────────────────────────────
class _FloorSection extends StatefulWidget {
  final Dio dio;
  final dynamic floor;
  final Future<void> Function() onAddSlot;
  final Function(int, String) onDeleteSlot;
  final Future<void> Function(int, String) onCheckoutSlot;

  const _FloorSection({required this.dio, required this.floor, required this.onAddSlot, required this.onDeleteSlot, required this.onCheckoutSlot});

  @override
  State<_FloorSection> createState() => _FloorSectionState();
}

class _FloorSectionState extends State<_FloorSection> {
  List<dynamic> _slots = [];
  bool _expanded = false;
  bool _loadingSlots = false;

  Future<void> _loadSlots() async {
    setState(() => _loadingSlots = true);
    try {
      final res = await widget.dio.get('/admin/floors/${widget.floor['id']}/slots');
      setState(() { _slots = res.data; _loadingSlots = false; });
    } catch (_) {
      setState(() => _loadingSlots = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.layers, color: Color(0xFF1565C0)),
            title: Text('Floor ${widget.floor['floor_number']}', style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(_slots.isEmpty && !_expanded ? 'Tap to view slots' : '${_slots.length} slots'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(icon: const Icon(Icons.add, color: Colors.green), tooltip: 'Add slot', onPressed: () async { await widget.onAddSlot(); _loadSlots(); }),
                Icon(_expanded ? Icons.expand_less : Icons.expand_more),
              ],
            ),
            onTap: () {
              setState(() => _expanded = !_expanded);
              if (_expanded && _slots.isEmpty) _loadSlots();
            },
          ),
          if (_expanded)
            _loadingSlots
              ? const Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())
              : _slots.isEmpty
                ? const Padding(padding: EdgeInsets.all(12), child: Text('No slots yet. Tap + to add one.', style: TextStyle(color: Colors.grey)))
                : Column(
                    children: _slots.map((s) {
                      final isCheckedIn = s['state'] == 'checked_in';
                      return ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          radius: 16,
                          backgroundColor: isCheckedIn ? Colors.red : Colors.green,
                          child: Text(
                            s['slot_code'].toString().length <= 2 ? s['slot_code'] : s['slot_code'].toString().substring(0, 2),
                            style: const TextStyle(color: Colors.white, fontSize: 10)),
                        ),
                        title: Text('Slot ${s['slot_code']}'),
                        subtitle: Text(s['state']),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isCheckedIn)
                              SizedBox(
                                height: 30,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.orange,
                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                    minimumSize: Size.zero,
                                    textStyle: const TextStyle(fontSize: 11),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  onPressed: () async {
                                    await widget.onCheckoutSlot(s['id'], s['slot_code']);
                                    _loadSlots();
                                  },
                                  child: const Text('Check Out'),
                                ),
                              ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                              onPressed: () async { await widget.onDeleteSlot(s['id'], s['slot_code']); _loadSlots(); },
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
        ],
      ),
    );
  }
}
