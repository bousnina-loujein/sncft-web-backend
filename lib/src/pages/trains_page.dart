import 'package:flutter/material.dart';
import '../services/api.dart';
import '../services/models.dart';

class TrainsPage extends StatefulWidget {
  const TrainsPage({super.key});
  @override
  State<TrainsPage> createState() => _TrainsPageState();
}

class _TrainsPageState extends State<TrainsPage> {
  late Future<List<PositionDoc>> future;

  @override
  void initState() {
    super.initState();
    future = Api.latest();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<PositionDoc>>(
      future: future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = snap.data ?? const [];
        if (data.isEmpty) return const Center(child: Text('No trains yet.'));
        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemBuilder: (_, i) {
            final p = data[i];
            return ListTile(
              leading: const Icon(Icons.train),
              title: Text(p.trainId),
              subtitle: Text('Lat ${p.latitude.toStringAsFixed(5)}, Lng ${p.longitude.toStringAsFixed(5)} — ${DateTime.fromMillisecondsSinceEpoch(p.ts)}'),
            );
          },
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemCount: data.length,
        );
      },
    );
  }
}
