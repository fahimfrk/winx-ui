import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/platform_bridge.dart';
import '../../wp81/widgets/metro_controls.dart';
import '../../wp81/wp81_palette.dart';

class ContactPerson {
  final String id;
  String name;
  String phone;
  String email;

  ContactPerson({
    required this.id,
    required this.name,
    this.phone = '',
    this.email = '',
  });

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'phone': phone, 'email': email};

  factory ContactPerson.fromJson(Map<String, dynamic> json) => ContactPerson(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        phone: json['phone']?.toString() ?? '',
        email: json['email']?.toString() ?? '',
      );
}

/// WP8.1 People Hub Panorama (recent, all, what's new + contact card + editor).
class PeopleApp extends StatefulWidget {
  final WP81Palette palette;
  final ValueChanged<String>? onCallNumber;
  final ValueChanged<String>? onTextNumber;

  const PeopleApp({
    super.key,
    required this.palette,
    this.onCallNumber,
    this.onTextNumber,
  });

  @override
  State<PeopleApp> createState() => _PeopleAppState();
}

class _PeopleAppState extends State<PeopleApp> {
  static const _storageKey = 'metro_people_contacts';
  List<ContactPerson> _contacts = [];
  ContactPerson? _selected;
  bool _editing = false;
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final deviceContacts = await PlatformBridge.getContacts();
    if (deviceContacts.isNotEmpty) {
      setState(() {
        _contacts = deviceContacts.map(ContactPerson.fromJson).toList();
      });
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null) {
      final list = jsonDecode(raw) as List;
      setState(() {
        _contacts = list.map((e) => ContactPerson.fromJson(e as Map<String, dynamic>)).toList();
      });
    } else {
      _contacts = [
        ContactPerson(id: '1', name: 'Alice Lind', phone: '+1 555 0101', email: 'alice@outlook.com'),
        ContactPerson(id: '2', name: 'Marcus Jensen', phone: '+1 555 0142', email: 'marcus@live.com'),
        ContactPerson(id: '3', name: 'Sofia Korhonen', phone: '+358 40 555 0199', email: 'sofia@nokia.fi'),
      ];
      _save();
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(_contacts.map((e) => e.toJson()).toList()));
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    if (_editing) return _buildEditor(p);
    if (_selected != null) return _buildCard(_selected!, p);

    final sorted = List<ContactPerson>.from(_contacts)
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return Column(
      children: [
        Expanded(
          child: MetroPanorama(
            title: 'people',
            sections: const ['all', 'recent', "what's new"],
            palette: p,
            children: [
              _buildAll(sorted, p),
              _buildAll(sorted.take(4).toList(), p),
              Center(
                child: Text(
                  'all caught up',
                  style: TextStyle(fontFamily: 'SegoeUI', fontSize: 18, color: p.foregroundSubtle),
                ),
              ),
            ],
          ),
        ),
        MetroAppBar(
          palette: p,
          primary: [
            MetroCommand(
              label: 'new contact',
              icon: Icons.person_add_alt_1,
              onTap: () {
                _selected = null;
                _nameCtrl.clear();
                _phoneCtrl.clear();
                _emailCtrl.clear();
                setState(() => _editing = true);
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAll(List<ContactPerson> list, WP81Palette p) {
    return ListView.builder(
      itemCount: list.length,
      itemBuilder: (context, idx) {
        final c = list[idx];
        return InkWell(
          onTap: () => setState(() => _selected = c),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  color: p.accent,
                  alignment: Alignment.center,
                  child: Text(
                    c.initials,
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 14),
                Text(
                  c.name,
                  style: TextStyle(
                    fontFamily: 'SegoeUI',
                    fontSize: 21,
                    fontWeight: FontWeight.w300,
                    color: p.foreground,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCard(ContactPerson c, WP81Palette p) {
    return Container(
      color: p.background,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                icon: Icon(Icons.arrow_back, color: p.foreground),
                onPressed: () => setState(() => _selected = null),
              ),
              const Spacer(),
              IconButton(
                icon: Icon(Icons.edit, color: p.foreground),
                onPressed: () {
                  _nameCtrl.text = c.name;
                  _phoneCtrl.text = c.phone;
                  _emailCtrl.text = c.email;
                  setState(() => _editing = true);
                },
              ),
              IconButton(
                icon: Icon(Icons.delete_outline, color: p.foregroundSubtle),
                onPressed: () {
                  setState(() {
                    _contacts.remove(c);
                    _selected = null;
                  });
                  _save();
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            c.name,
            style: TextStyle(
              fontFamily: 'SegoeUI',
              fontSize: 38,
              fontWeight: FontWeight.w300,
              color: p.foreground,
            ),
          ),
          const SizedBox(height: 20),
          if (c.phone.isNotEmpty) ...[
            InkWell(
              onTap: () => widget.onCallNumber?.call(c.phone),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('call mobile', style: TextStyle(color: p.accent, fontSize: 16)),
                    Text(c.phone, style: TextStyle(color: p.foreground, fontSize: 22, fontWeight: FontWeight.w300)),
                  ],
                ),
              ),
            ),
            InkWell(
              onTap: () => widget.onTextNumber?.call(c.phone),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text('text mobile', style: TextStyle(color: p.accent, fontSize: 18)),
              ),
            ),
          ],
          if (c.email.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('email', style: TextStyle(color: p.foregroundSubtle, fontSize: 14)),
                  Text(c.email, style: TextStyle(color: p.foreground, fontSize: 18)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEditor(WP81Palette p) {
    return Container(
      color: p.background,
      padding: const EdgeInsets.all(18),
      child: ListView(
        children: [
          Text(
            _selected == null ? 'new contact' : 'edit contact',
            style: TextStyle(fontFamily: 'SegoeUI', fontSize: 32, fontWeight: FontWeight.w300, color: p.foreground),
          ),
          const SizedBox(height: 16),
          TextField(controller: _nameCtrl, style: const TextStyle(color: Colors.black), decoration: p.fieldDecoration(hintText: 'name')),
          const SizedBox(height: 12),
          TextField(controller: _phoneCtrl, style: const TextStyle(color: Colors.black), decoration: p.fieldDecoration(hintText: 'phone')),
          const SizedBox(height: 12),
          TextField(controller: _emailCtrl, style: const TextStyle(color: Colors.black), decoration: p.fieldDecoration(hintText: 'email')),
          const SizedBox(height: 20),
          Row(
            children: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: p.accent, foregroundColor: Colors.white),
                onPressed: () {
                  if (_nameCtrl.text.trim().isEmpty) return;
                  setState(() {
                    if (_selected != null) {
                      _selected!.name = _nameCtrl.text.trim();
                      _selected!.phone = _phoneCtrl.text.trim();
                      _selected!.email = _emailCtrl.text.trim();
                    } else {
                      _contacts.add(ContactPerson(
                        id: DateTime.now().millisecondsSinceEpoch.toString(),
                        name: _nameCtrl.text.trim(),
                        phone: _phoneCtrl.text.trim(),
                        email: _emailCtrl.text.trim(),
                      ));
                    }
                    _editing = false;
                  });
                  _save();
                },
                child: const Text('save'),
              ),
              const SizedBox(width: 12),
              TextButton(
                onPressed: () => setState(() => _editing = false),
                child: Text('cancel', style: TextStyle(color: p.foreground)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
