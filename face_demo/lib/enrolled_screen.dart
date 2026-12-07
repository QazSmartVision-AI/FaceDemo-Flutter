import 'package:material_ui/material_ui.dart';

import 'face_store.dart';
import 'services.dart';
import 'ui.dart';

/// The enrolled people, with delete and delete all.
class EnrolledScreen extends StatefulWidget {
  const EnrolledScreen({super.key});

  @override
  State<EnrolledScreen> createState() => _EnrolledScreenState();
}

class _EnrolledScreenState extends State<EnrolledScreen> {
  FaceStore? _store;

  @override
  void initState() {
    super.initState();
    Services.store().then((s) => setState(() => _store = s));
  }

  Future<bool> _confirm(String title, String message) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
          ],
        ),
      ) ??
      false;

  Future<void> _delete(Person person) async {
    if (!await _confirm('Delete ${person.name}?',
        'Their face data will be removed from this device.')) {
      return;
    }
    await _store!.delete(person.id);
    setState(() {});
  }

  Future<void> _deleteAll() async {
    if (!await _confirm('Delete all enrolled faces?',
        "Everyone's face data will be removed from this device.")) {
      return;
    }
    await _store!.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final people = _store?.people ?? [];
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Enrolled faces'),
        actions: [
          if (people.isNotEmpty)
            TextButton(onPressed: _deleteAll, child: const Text('Delete all')),
        ],
      ),
      body: _store == null
          ? const Center(child: CircularProgressIndicator())
          : people.isEmpty
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.groups_outlined, size: 56, color: theme.colorScheme.onSurfaceVariant),
                    const SizedBox(height: 12),
                    Text('No faces enrolled', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    const Text('Use Enroll face on the home screen to add people.'),
                  ]),
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: people.length,
                  separatorBuilder: (_, _) => const Divider(height: 1, indent: 88),
                  itemBuilder: (context, i) {
                    final p = people[i];
                    final date = MaterialLocalizations.of(context).formatMediumDate(p.enrolledAt);
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      leading: FaceThumb(image: FileImage(p.thumbnail), size: 56),
                      title: Text(p.name),
                      subtitle: Text('${p.photoCount} ${p.photoCount == 1 ? 'photo' : 'photos'} · $date'),
                      trailing: IconButton(
                        tooltip: 'Delete',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _delete(p),
                      ),
                    );
                  },
                ),
    );
  }
}
