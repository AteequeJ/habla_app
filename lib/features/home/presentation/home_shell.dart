import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../chats/presentation/chats_screen.dart';
import '../../progress/data/progress_repository.dart';
import '../../progress/presentation/progress_screen.dart';
import '../../scenarios/presentation/scenarios_screen.dart';

/// Home: free-form chats with contacts, guided role-play scenes with a goal, and progress.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _tab = 0;

  static const _tabs = [
    (icon: Icons.chat_bubble_outline_rounded, selected: Icons.chat_bubble_rounded, label: 'Chats'),
    (icon: Icons.theater_comedy_outlined, selected: Icons.theater_comedy, label: 'Escenas'),
    (icon: Icons.insights_outlined, selected: Icons.insights, label: 'Progreso'),
  ];

  static const _progressTab = 2;

  void _select(int i) {
    // Chats and scenes add to it while its tab is hidden.
    if (i == _progressTab) ref.invalidate(progressProvider);
    setState(() => _tab = i);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        // The tab bar floats over the lists, which leave room for it at the bottom.
        extendBody: true,
        body: IndexedStack(
          // Keeps each tab's scroll position and loaded data when switching.
          index: _tab,
          children: const [ChatsScreen(), ScenariosScreen(), ProgressScreen()],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Center(
              heightFactor: 1,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(40),
                  boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 24, offset: Offset(0, 8))],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (i, t) in _tabs.indexed)
                      _TabButton(
                        icon: i == _tab ? t.selected : t.icon,
                        label: t.label,
                        selected: i == _tab,
                        onTap: () => _select(i),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

/// A round icon; the selected one grows into a lime pill with its label.
class _TabButton extends StatelessWidget {
  const _TabButton({required this.icon, required this.label, required this.selected, required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.ink : AppColors.text;
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          height: 52,
          padding: EdgeInsets.symmetric(horizontal: selected ? 20 : 15),
          decoration: BoxDecoration(
            color: selected ? AppColors.lime : Colors.transparent,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: fg, size: 22),
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: selected
                    ? Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(
                          label,
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge
                              ?.copyWith(color: fg, fontWeight: FontWeight.w600, fontSize: 15),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
