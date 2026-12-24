import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/svc.dart';
import '../widgets/common.dart';

class PrivacyDropdown extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const PrivacyDropdown({super.key, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) => DropdownButton<String>(
        value: value,
        underline: const SizedBox.shrink(),
        items: const [
          DropdownMenuItem(value: 'public', child: Text('🌐 Public')),
          DropdownMenuItem(value: 'friends', child: Text('👥 Friends')),
          DropdownMenuItem(value: 'private', child: Text('🔒 Only me')),
        ],
        onChanged: (v) => onChanged(v!),
      );
}

class ComposeScreen extends StatefulWidget {
  const ComposeScreen({super.key});
  @override
  State<ComposeScreen> createState() => _ComposeScreenState();
}

class _ComposeScreenState extends State<ComposeScreen> {
  final _text = TextEditingController();
  final _images = <XFile>[];
  final _previews = <Uint8List>[];
  String _privacy = 'friends';
  bool _busy = false;

  Future<void> _pick() async {
    final f = await ImagePicker().pickMultiImage(limit: 10);
    for (final x in f) {
      if (_images.length >= 10) break;
      _images.add(x);
      _previews.add(await x.readAsBytes());
    }
    if (mounted) setState(() {});
  }

  Future<void> _post() async {
    if (!Svc.me.emailVerified) return snack(context, 'Please verify your email before posting.', err: true);
    final text = _text.text.trim();
    if (text.isEmpty && _images.isEmpty) return snack(context, 'Write something or add a photo.', err: true);
    setState(() => _busy = true);
    final ok = await guarded(context, () => Svc.createPost(text: text, images: _images, privacy: _privacy));
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Post', style: TextStyle(fontSize: 20, color: null)),
        actions: [Padding(padding: const EdgeInsets.only(right: 8), child: FilledButton(onPressed: _busy ? null : _post, child: _busy ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Post')))],
      ),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Row(children: [
          FutureBuilder<M>(future: Svc.user(Svc.uid), builder: (_, s) => Avatar(s.data)),
          const SizedBox(width: 10),
          Expanded(child: FutureBuilder<M>(future: Svc.user(Svc.uid), builder: (_, s) => Text(s.data?['fullName'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)))),
          PrivacyDropdown(value: _privacy, onChanged: (v) => setState(() => _privacy = v)),
        ]),
        TextField(controller: _text, maxLines: 8, maxLength: 5000, decoration: const InputDecoration(hintText: 'Write something…', border: InputBorder.none)),
        if (_previews.isNotEmpty)
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (var i = 0; i < _previews.length; i++)
              Stack(clipBehavior: Clip.none, children: [
                ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.memory(_previews[i], width: 84, height: 84, fit: BoxFit.cover)),
                Positioned(
                  top: -6, right: -6,
                  child: GestureDetector(
                    onTap: () => setState(() { _images.removeAt(i); _previews.removeAt(i); }),
                    child: const CircleAvatar(radius: 10, backgroundColor: Colors.black87, child: Icon(Icons.close, size: 12, color: Colors.white)),
                  ),
                ),
              ]),
          ]),
        const SizedBox(height: 10),
        OutlinedButton.icon(onPressed: _images.length >= 10 ? null : _pick, icon: const Icon(Icons.photo_library_outlined), label: Text('Photos (${_images.length}/10)')),
      ]),
    );
  }
}
