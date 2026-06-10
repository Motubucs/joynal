import 'package:flutter/material.dart';
import '../calendar/calendar_page.dart';
import '../profile/profile_page.dart';
import '../journal/journal_list_page.dart';
import '../showcase/showcase_page.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int _currentIndex = 0; // Index 0 is Home (Profile)
  int _previousIndex = 0;

  Widget _getPage(int index) {
    switch (index) {
      case 0:
        return const ProfilePage(key: ValueKey(0), showWelcome: true);
      case 1:
        return const CalendarPage(key: ValueKey(1));
      case 2:
        return const JournalListPage(key: ValueKey(2));
      case 3:
        return const ShowcasePage(key: ValueKey(3));
      default:
        return const SizedBox.shrink(key: ValueKey(-1));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          final childIndex = (child.key as ValueKey<int>?)?.value ?? 0;
          final isIncoming = childIndex == _currentIndex;
          final isForward = _currentIndex > _previousIndex;
          
          Offset beginOffset;
          if (isIncoming) {
            beginOffset = isForward ? const Offset(1.0, 0.0) : const Offset(-1.0, 0.0);
          } else {
            beginOffset = isForward ? const Offset(-1.0, 0.0) : const Offset(1.0, 0.0);
          }

          final slideAnimation = Tween<Offset>(begin: beginOffset, end: Offset.zero).animate(animation);
          return SlideTransition(
            position: slideAnimation,
            child: FadeTransition(
              opacity: animation,
              child: child,
            ),
          );
        },
        child: _getPage(_currentIndex),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          if (index != _currentIndex) {
            setState(() {
              _previousIndex = _currentIndex;
              _currentIndex = index;
            });
          }
        },
        selectedItemColor: theme.bottomNavigationBarTheme.selectedItemColor,
        unselectedItemColor: theme.bottomNavigationBarTheme.unselectedItemColor,
        backgroundColor: theme.bottomNavigationBarTheme.backgroundColor,
        elevation: theme.bottomNavigationBarTheme.elevation,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_month_outlined),
            activeIcon: Icon(Icons.calendar_month),
            label: 'Calendar',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.menu_book_outlined),
            activeIcon: Icon(Icons.menu_book),
            label: 'Journal',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.collections_outlined),
            activeIcon: Icon(Icons.collections),
            label: 'Showcase',
          ),
        ],
      ),
    );
  }
}

