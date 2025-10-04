// lib/src/pages/map_page.dart
import 'dart:convert';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../core/api_client.dart';
import '../services/auth_service.dart';
import 'login_page.dart';

class MapPage extends StatefulWidget {
  const MapPage({super.key});
  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  bool _loading = true;
  String? _error;
  List<_MarkerData> _markers = const [];

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    if (!AuthService.I.isLoggedIn) {
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginPage()),
          (_) => false,
        );
      }
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // 1) Prefer combined Nest endpoint (uses fallback to trains)
      final res1 = await ApiClient.I.get('trains/latest');
      dynamic raw = (res1.statusCode == 200 && res1.body.isNotEmpty)
          ? jsonDecode(res1.body)
          : [];

      // 2) Fallback to alias /api/latest ONLY if needed
      if (raw is! List || raw.isEmpty) {
        final res2 = await ApiClient.I.get('latest');
        raw = (res2.statusCode == 200 && res2.body.isNotEmpty)
            ? jsonDecode(res2.body)
            : [];
      }

      final list = (raw is List) ? raw : <dynamic>[];

      final markers = <_MarkerData>[];
      for (final e in list) {
        if (e is! Map) continue;
        final id = (e['trainId'] ?? e['id'] ?? '').toString();

        // GeoJSON first
        List? coords = (e['loc'] is Map) ? (e['loc']['coordinates'] as List?) : null;
        num? lng = (coords != null && coords.isNotEmpty) ? coords[0] as num? : null;
        num? lat = (coords != null && coords.length > 1) ? coords[1] as num? : null;

        // Fallback to flat fields
        lat ??= (e['latitude'] as num?) ?? (e['lat'] as num?);
        lng ??= (e['longitude'] as num?) ?? (e['lon'] as num?);

        if (lat != null && lng != null) {
          markers.add(_MarkerData(
            id: id,
            latLng: LatLng(lat.toDouble(), lng.toDouble()),
          ));
        }
      }

      if (!mounted) return;
      setState(() {
        _markers = markers;
        _loading = false;
        _error = null;
      });

      if (markers.isEmpty && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No train positions yet. Insert a train or feed Node-RED.'),
            duration: Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _logout() {
    AuthService.I.logout();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FB),
      body: Stack(
        children: [
          const _Backdrop(),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      _GlassCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        radius: 16,
                        child: Text(
                          'Live Map',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const Spacer(),
                      _ControlsPill(
                        onRefresh: _loading ? null : _refresh,
                        onLogout: _logout,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: _GlassCard(
                      radius: 18,
                      elevation: 20,
                      clip: true,
                      child: _buildBody(cs),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(ColorScheme cs) {
    if (_loading) return const Center(child: _Spinner());
    if (_error != null) return _ErrorState(message: _error!, onRetry: _refresh);

    final markers = _markers
        .map(
          (m) => Marker(
            point: m.latLng,
            width: 44,
            height: 44,
            child: Tooltip(
              message: m.id.isEmpty ? 'Train' : m.id,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black.withOpacity(0.85),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.25),
                      blurRadius: 10,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: const Icon(Icons.train, color: Colors.white, size: 22),
              ),
            ),
          ),
        )
        .toList();

    return FlutterMap(
      options: const MapOptions(
        initialCenter: LatLng(36.8, 10.1),
        initialZoom: 6.6,
      ),
      children: const [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'sncft_web',
        ),
        // markers added below in a separate layer:
      ],
    ).copyWith(
      children: [
        const TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'sncft_web',
        ),
        MarkerLayer(markers: markers),
        Align(
          alignment: Alignment.bottomLeft,
          child: Padding(
            padding: EdgeInsets.all(12),
            child: _GlassCard(
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.directions_transit, size: 18),
                  SizedBox(width: 6),
                  Text('Train'),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/* ===== visuals / helpers ===== */

class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(-0.9, -1),
              end: Alignment(0.9, 1),
              colors: [Color(0xFFF6F7FB), Color(0xFFEFF1F8)],
            ),
          ),
        ),
        Positioned(
          left: -80,
          top: 60,
          child: _Blob(size: 260, color: const Color(0xFF6F86D6).withOpacity(0.20)),
        ),
        Positioned(
          right: -70,
          top: 120,
          child: _Blob(size: 300, color: const Color(0xFFB9B0C8).withOpacity(0.18)),
        ),
      ],
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
      ),
    );
  }
}

class _GlassCard extends StatelessWidget {
  const _GlassCard({
    required this.child,
    this.padding,
    this.radius = 14,
    this.elevation = 12,
    this.clip = false,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double radius;
  final double elevation;
  final bool clip;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? Colors.white10 : Colors.black12;

    final content = Container(
      padding: padding ?? const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF171A1F) : Colors.white,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.35 : 0.08),
            blurRadius: elevation,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );

    if (clip) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: content,
      );
    }
    return content;
  }
}

class _ControlsPill extends StatelessWidget {
  const _ControlsPill({required this.onRefresh, required this.onLogout});

  final VoidCallback? onRefresh;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return _GlassCard(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _SoftIcon(icon: Icons.refresh_rounded, onTap: onRefresh),
          const SizedBox(width: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              backgroundColor: cs.primary,
              foregroundColor: cs.onPrimary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 1,
            ),
            onPressed: onLogout,
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text('Logout'),
          ),
        ],
      ),
    );
  }
}

class _SoftIcon extends StatelessWidget {
  const _SoftIcon({required this.icon, this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final enabled = onTap != null;

    return Material(
      color: isDark ? cs.surfaceContainerHighest : cs.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(
            icon,
            size: 20,
            color: (enabled ? cs.onSurface : cs.onSurface.withOpacity(0.4)).withOpacity(0.9),
          ),
        ),
      ),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner({this.size = 28});
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: size,
      width: size,
      child: const CircularProgressIndicator(strokeWidth: 3),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 42, color: theme.colorScheme.error),
            const SizedBox(height: 12),
            Text('Failed to load markers', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall!.copyWith(
                color: theme.colorScheme.onSurface.withOpacity(0.7),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

class _MarkerData {
  final String id;
  final LatLng latLng;
  const _MarkerData({required this.id, required this.latLng});
}
