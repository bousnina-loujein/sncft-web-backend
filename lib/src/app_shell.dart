// lib/src/app_shell.dart
import 'dart:convert';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'services/auth_service.dart';
import 'core/api_client.dart';
import 'pages/login_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  // UI state
  bool _dark = false;
  bool _loading = true;
  String? _error;

  // data
  List<_MarkerData> _markers = const [];

  @override
  void initState() {
    super.initState();
    _refreshMarkers(initial: true);
  }

  Future<void> _refreshMarkers({bool initial = false}) async {
    if (!AuthService.I.isLoggedIn) {
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginPage()),
          (_) => false,
        );
      }
      return;
    }

    if (!initial) setState(() => _loading = true);
    try {
      final res = await ApiClient.I.get('/latest');
      if (res.statusCode != 200) {
        throw Exception('GET /api/latest -> ${res.statusCode}: ${res.body}');
      }

      final raw = jsonDecode(res.body);

      // Accept: a list OR a single object
      final list = raw is List
          ? raw
          : raw is Map<String, dynamic>
              ? <dynamic>[raw]
              : <dynamic>[];

      // Accept both schemas:
      // 1) { loc: { coordinates: [lng, lat] }, trainId }
      // 2) { latitude, longitude, trainId }
      final next = <_MarkerData>[];
      for (final e in list) {
        if (e is! Map) continue;

        final id = (e['trainId'] ?? '').toString();

        // GeoJSON style
        final loc = (e['loc']?['coordinates'] as List?) ?? const [];
        final lngFromLoc = (loc.isNotEmpty ? loc[0] : null) as num?;
        final latFromLoc = (loc.length > 1 ? loc[1] : null) as num?;

        // Flat style
        final latFlat = e['latitude'] as num?;
        final lngFlat = e['longitude'] as num?;

        final lat = (latFromLoc ?? latFlat)?.toDouble();
        final lng = (lngFromLoc ?? lngFlat)?.toDouble();

        if (lat != null && lng != null) {
          next.add(_MarkerData(id: id, latLng: LatLng(lat, lng)));
        }
      }

      if (!mounted) return;
      setState(() {
        _markers = next;
        _error = null;
        _loading = false;
      });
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
    if (!AuthService.I.isLoggedIn) return const LoginPage();

    // very subtle page bg (no blobs/gradients)
    final bg = _dark ? const Color(0xFF101214) : const Color(0xFFF5F6FA);

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          children: [
            // ================== FLOATING HEADER ==================
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: _FloatingHeader(
                dark: _dark,
                title: 'Live Map',
                onRefresh: _loading ? null : () => _refreshMarkers(),
                onToggleTheme: () => setState(() => _dark = !_dark),
                onLogout: _logout,
              ),
            ),
            // ================== CONTENT (MAP CARD) ===============
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: _dark ? const Color(0xFF171A1F) : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _dark ? Colors.white12 : Colors.black12),
                    boxShadow: _dark
                        ? []
                        : [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.06),
                              blurRadius: 22,
                              offset: const Offset(0, 12),
                            ),
                          ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: _buildBody(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: _Spinner());
    if (_error != null) {
      return _ErrorState(message: _error!, onRetry: _refreshMarkers);
    }

    final markers = _markers
        .map((m) => Marker(
              point: m.latLng,
              width: 40,
              height: 40,
              child: Tooltip(
                message: m.id.isEmpty ? 'Train' : m.id,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black.withOpacity(0.82),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(Icons.train, size: 22, color: Colors.white),
                ),
              ),
            ))
        .toList();

    return FlutterMap(
      options: const MapOptions(initialCenter: LatLng(36.8, 10.1), initialZoom: 6.6),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'sncft_web',
        ),
        MarkerLayer(markers: markers),

        Align(
          alignment: Alignment.bottomLeft,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: _GlassTray(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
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

/* ================= helpers & widgets ================= */

class _MarkerData {
  final String id;
  final LatLng latLng;
  const _MarkerData({required this.id, required this.latLng});
}

class _Spinner extends StatelessWidget {
  const _Spinner({this.size = 28});
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: size,
        width: size,
        child: const CircularProgressIndicator(strokeWidth: 3),
      );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 42, color: t.colorScheme.error),
            const SizedBox(height: 12),
            Text('Failed to load markers', style: t.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: t.textTheme.bodySmall!.copyWith(
                color: t.colorScheme.onSurface.withOpacity(0.7),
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

/// Frosted glass chip used for the small badge
class _GlassTray extends StatelessWidget {
  const _GlassTray({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withOpacity(.06) : Colors.white.withOpacity(.55),
            border: Border.all(color: isDark ? Colors.white12 : Colors.black12),
            borderRadius: BorderRadius.circular(14),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Floating header that matches the sign-in feel (clean, glassy, minimal).
class _FloatingHeader extends StatelessWidget {
  const _FloatingHeader({
    required this.dark,
    required this.title,
    required this.onRefresh,
    required this.onToggleTheme,
    required this.onLogout,
  });

  final bool dark;
  final String title;
  final VoidCallback? onRefresh;
  final VoidCallback onToggleTheme;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: dark ? Colors.white.withOpacity(.05) : Colors.white.withOpacity(.8),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: (dark ? cs.outlineVariant : cs.outline).withOpacity(.25)),
            boxShadow: dark
                ? []
                : [
                    BoxShadow(
                      color: Colors.black.withOpacity(.06),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
          ),
          child: Row(
            children: [
              Text(
                title,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              _IconButtonSoft(
                tooltip: 'Refresh',
                icon: Icons.refresh_rounded,
                onTap: onRefresh,
              ),
              const _HeaderDivider(),
              _IconButtonSoft(
                tooltip: dark ? 'Light mode' : 'Dark mode',
                icon: dark ? Icons.dark_mode : Icons.light_mode,
                onTap: onToggleTheme,
              ),
              const SizedBox(width: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: onLogout,
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text('Logout'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderDivider extends StatelessWidget {
  const _HeaderDivider();
  @override
  Widget build(BuildContext context) => Container(
        width: 1,
        height: 22,
        margin: const EdgeInsets.symmetric(horizontal: 8),
        color: Theme.of(context).colorScheme.outline.withOpacity(.25),
      );
}

class _IconButtonSoft extends StatelessWidget {
  const _IconButtonSoft({
    required this.icon,
    required this.onTap,
    required this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final enabled = onTap != null;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Icon(
              icon,
              size: 20,
              color: (enabled ? cs.onSurface : cs.onSurface.withOpacity(.35))
                  .withOpacity(.85),
            ),
          ),
        ),
      ),
    );
  }
}
