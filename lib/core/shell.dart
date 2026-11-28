import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/auth_provider.dart';
import '../providers/caja_provider.dart';
import 'theme.dart';

const _kSidebarW = 224.0;
const _kMobile = 768.0;

// ── Navigation entries ────────────────────────────────────────────────────────

class _Nav {
  final String path;
  final String label;
  final IconData icon;
  const _Nav(this.path, this.label, this.icon);
}

const _navItems = [
  _Nav('/dashboard',    'Inicio',     Icons.home_outlined),
  _Nav('/vencimientos', 'Vencen',     Icons.warning_amber_outlined),
  _Nav('/aforo',        'Aforo',      Icons.schedule_outlined),
  _Nav('/caja',         'Caja',       Icons.point_of_sale_outlined),
  _Nav('/asistencia',   'Asistencia', Icons.how_to_reg_outlined),
];

bool _isActive(String location, String path) {
  if (path == '/dashboard') {
    return location == '/dashboard' || location.startsWith('/clientes');
  }
  return location.startsWith(path);
}

// ── AppShell ──────────────────────────────────────────────────────────────────

class AppShell extends ConsumerWidget {
  final Widget child;
  final String location;
  const AppShell({super.key, required this.child, required this.location});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isMobile = MediaQuery.sizeOf(context).width < _kMobile;
    final vencCount = ref.watch(vencimientosProvider).valueOrNull?.length ?? 0;
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;

    void go(String p) => context.go(p);

    void toggleTheme() {
      ref.read(themeModeProvider.notifier).state =
          isDark ? ThemeMode.light : ThemeMode.dark;
    }

    Future<void> logout() async {
      await ref.read(authRepositoryProvider).signOut();
      if (context.mounted) context.go('/login');
    }

    if (isMobile) {
      return PopScope(
        canPop: location == '/dashboard',
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) go('/dashboard');
        },
        child: Scaffold(
          body: child,
          bottomNavigationBar: _BottomNav(
            location: location,
            vencCount: vencCount,
            isDark: isDark,
            onTap: go,
          ),
        ),
      );
    }

    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Row(
        children: [
          _Sidebar(
            location: location,
            vencCount: vencCount,
            isDark: isDark,
            onNavigate: go,
            onToggleTheme: toggleTheme,
            onLogout: logout,
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

// ── Sidebar (desktop) ─────────────────────────────────────────────────────────

class _Sidebar extends StatelessWidget {
  final String location;
  final int vencCount;
  final bool isDark;
  final void Function(String) onNavigate;
  final VoidCallback onToggleTheme;
  final Future<void> Function() onLogout;

  const _Sidebar({
    required this.location,
    required this.vencCount,
    required this.isDark,
    required this.onNavigate,
    required this.onToggleTheme,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dim = isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;
    final ink = isDark ? OlympoColors.accentInkD : OlympoColors.accentInkL;

    return Container(
      width: _kSidebarW,
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(right: BorderSide(color: cs.outline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Brand ────────────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
            decoration: BoxDecoration(
              border: Border(
                  bottom: BorderSide(color: cs.outline.withValues(alpha: .5))),
            ),
            child: Row(children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: OlympoColors.accent,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text('Ω',
                    style: GoogleFonts.archivo(
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                        color: ink)),
              ),
              const SizedBox(width: 12),
              Text('OLYMPO',
                  style: GoogleFonts.archivo(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      letterSpacing: .16,
                      color: cs.onSurface)),
            ]),
          ),
          // ── Nav items ────────────────────────────────────────────────────
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _navItems.map((item) {
                  final badge =
                      item.path == '/vencimientos' ? vencCount : 0;
                  return _SidebarItem(
                    item: item,
                    active: _isActive(location, item.path),
                    badge: badge,
                    isDark: isDark,
                    onTap: () => onNavigate(item.path),
                  );
                }).toList(),
              ),
            ),
          ),
          // ── Footer ───────────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: cs.outline)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SidebarAction(
                  icon: isDark
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                  label: isDark ? 'Tema claro' : 'Tema oscuro',
                  color: dim,
                  onTap: onToggleTheme,
                ),
                _SidebarAction(
                  icon: Icons.logout,
                  label: 'Cerrar sesión',
                  color: dim,
                  onTap: () => onLogout(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final _Nav item;
  final bool active;
  final int badge;
  final bool isDark;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.item,
    required this.active,
    required this.badge,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accentText =
        isDark ? OlympoColors.darkAccentText : OlympoColors.lightAccentText;
    final accentSoft =
        isDark ? OlympoColors.darkAccentSoft : OlympoColors.lightAccentSoft;
    final dim = isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;
    final warn = isDark ? OlympoColors.darkWarn : OlympoColors.lightWarn;
    final ink = isDark ? OlympoColors.accentInkD : OlympoColors.accentInkL;

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: active ? accentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(OlympoRadius.card),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(OlympoRadius.card),
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(children: [
              Icon(item.icon,
                  size: 18, color: active ? accentText : dim),
              const SizedBox(width: 10),
              Expanded(
                child: Text(item.label,
                    style: GoogleFonts.hankenGrotesk(
                        fontSize: 14,
                        fontWeight:
                            active ? FontWeight.w600 : FontWeight.w500,
                        color: active ? accentText : dim)),
              ),
              if (badge > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: warn,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text('$badge',
                      style: GoogleFonts.jetBrainsMono(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: ink)),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _SidebarAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _SidebarAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(OlympoRadius.card),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(OlympoRadius.card),
        child: Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 10),
            Text(label,
                style:
                    GoogleFonts.hankenGrotesk(fontSize: 13.5, color: color)),
          ]),
        ),
      ),
    );
  }
}

// ── Bottom nav (mobile) ───────────────────────────────────────────────────────

class _BottomNav extends StatelessWidget {
  final String location;
  final int vencCount;
  final bool isDark;
  final void Function(String) onTap;

  const _BottomNav({
    required this.location,
    required this.vencCount,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final activeColor =
        isDark ? OlympoColors.darkAccentText : OlympoColors.lightAccentText;
    final muteColor =
        isDark ? OlympoColors.darkTextMute : OlympoColors.lightTextMute;
    final warn = isDark ? OlympoColors.darkWarn : OlympoColors.lightWarn;
    final ink = isDark ? OlympoColors.accentInkD : OlympoColors.accentInkL;

    return Container(
      height: 64,
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(top: BorderSide(color: cs.outline)),
      ),
      child: Row(
        children: _navItems.map((item) {
          final on = _isActive(location, item.path);
          final isVenc = item.path == '/vencimientos';
          return Expanded(
            child: InkWell(
              onTap: () => onTap(item.path),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(item.icon,
                          size: 22, color: on ? activeColor : muteColor),
                      const SizedBox(height: 3),
                      Text(item.label,
                          style: GoogleFonts.hankenGrotesk(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: on ? activeColor : muteColor)),
                    ],
                  ),
                  if (isVenc && vencCount > 0)
                    Positioned(
                      top: 8,
                      right: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: warn,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text('$vencCount',
                            style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: ink)),
                      ),
                    ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
