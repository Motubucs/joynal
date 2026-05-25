import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/intl.dart';
import '../../controllers/calendar_controller.dart';
import '../../controllers/journal_controller.dart';
import '../../models/event_model.dart';
import '../../models/journal_model.dart';
import 'widgets/event_dialog.dart';
import '../journal/journal_list_page.dart';
import '../journal/journal_detail_page.dart';
import '../dashboard/widgets/interactive_task_item.dart';

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  final CalendarController _calendarController = CalendarController();
  final JournalController _journalController = JournalController();
  
  CalendarFormat _calendarFormat = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  
  List<Event> _allEvents = [];
  JournalEntry? _selectedJournal;

  @override
  void initState() {
    super.initState();
    _selectedDay = _focusedDay;
    _calendarController.getUserEvents().listen((events) {
      if (mounted) {
        setState(() {
          _allEvents = events;
        });
      }
    });
    _loadJournalForDay(_focusedDay);
  }

  Future<void> _loadJournalForDay(DateTime day) async {
    try {
      final journal = await _journalController.getJournalForDate(day);
      if (mounted) {
        setState(() => _selectedJournal = journal);
      }
    } catch (e) {
      debugPrint('Error loading journal: $e');
    }
  }

  List<Event> _getEventsForDay(DateTime day) {
    return _allEvents.where((event) => isSameDay(event.date, day)).toList();
  }

  void _showEventDialog([Event? eventToEdit]) async {
    if (_selectedDay == null) return;
    
    final result = await showDialog(
      context: context,
      builder: (context) => EventDialog(
        selectedDate: _selectedDay!,
        eventToEdit: eventToEdit,
      ),
    );

    if (result != null && result is Map<String, dynamic>) {
      final title = result['title'] as String;
      final reminderTime = result['reminderTime'] as DateTime?;

      if (eventToEdit == null) {
        await _calendarController.addEvent(title, _selectedDay!, reminderTime: reminderTime);
      } else {
        await _calendarController.updateEvent(eventToEdit.id, title, _selectedDay!, reminderTime: reminderTime);
      }
    }
  }

  void _deleteEvent(Event event) async {
    final theme = Theme.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: theme.cardColor,
        title: Text('Delete Event?', style: TextStyle(color: theme.colorScheme.onSurface)),
        content: Text('This action cannot be undone.', style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.7))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel', style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.5))),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _calendarController.deleteEvent(event.id);
    }
  }

  Widget _buildUpcomingTasksStrip(ThemeData theme) {
    final upcomingEvents = _allEvents.where((e) => !e.isCompleted).toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Text(
            'UPCOMING TASKS',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
              letterSpacing: 1.2,
            ),
          ),
        ),
        SizedBox(
          height: 100,
          child: upcomingEvents.isEmpty
              ? _buildEmptyTaskCard(theme)
              : ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12.0),
                  itemCount: upcomingEvents.length + 1,
                  itemBuilder: (context, index) {
                    if (index == upcomingEvents.length) {
                      return _buildAddTaskCard(theme);
                    }
                    final event = upcomingEvents[index];
                    return _buildTaskCard(event, theme);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildEmptyTaskCard(ThemeData theme) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16.0),
      width: double.infinity,
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.onSurface.withOpacity(0.1)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _showEventDialog(),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add_circle_outline, color: theme.colorScheme.primary, size: 32),
              const SizedBox(height: 8),
              Text('Add New Task', style: TextStyle(color: theme.colorScheme.primary)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAddTaskCard(ThemeData theme) {
    return Container(
      width: 80,
      margin: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 4.0),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.onSurface.withOpacity(0.1)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _showEventDialog(),
          child: Center(
            child: Icon(Icons.add, color: theme.colorScheme.primary, size: 32),
          ),
        ),
      ),
    );
  }

  Widget _buildTaskCard(Event event, ThemeData theme) {
    final isOverdue = event.date.isBefore(DateTime.now()) && !isSameDay(event.date, DateTime.now());
    
    return Container(
      width: 140,
      margin: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 4.0),
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isOverdue ? Colors.red.withOpacity(0.3) : theme.colorScheme.onSurface.withOpacity(0.1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: isOverdue ? Colors.red : theme.colorScheme.primary,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  DateFormat('MMM d').format(event.date),
                  style: TextStyle(
                    fontSize: 10,
                    color: isOverdue ? Colors.red : theme.colorScheme.onSurface.withOpacity(0.6),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            event.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedEvents = _getEventsForDay(_selectedDay ?? _focusedDay);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('CALENDAR'),
      ),
      body: Column(
        children: [
          TableCalendar<Event>(
            firstDay: DateTime.utc(2020, 10, 16),
            lastDay: DateTime.utc(2030, 3, 14),
            focusedDay: _focusedDay,
            calendarFormat: _calendarFormat,
            selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
            eventLoader: _getEventsForDay,
            startingDayOfWeek: StartingDayOfWeek.monday,
            calendarStyle: CalendarStyle(
              outsideDaysVisible: false,
              defaultTextStyle: TextStyle(color: theme.colorScheme.onSurface),
              weekendTextStyle: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.7)),
              todayDecoration: BoxDecoration(
                color: theme.colorScheme.onSurface.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              todayTextStyle: TextStyle(color: theme.colorScheme.onSurface),
              selectedDecoration: BoxDecoration(
                color: theme.colorScheme.primary,
                shape: BoxShape.circle,
              ),
              markerDecoration: BoxDecoration(
                color: theme.colorScheme.primary,
                shape: BoxShape.circle,
              ),
            ),
            headerStyle: HeaderStyle(
              formatButtonVisible: false,
              titleCentered: true,
              titleTextStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface),
              leftChevronIcon: Icon(Icons.chevron_left, color: theme.colorScheme.onSurface),
              rightChevronIcon: Icon(Icons.chevron_right, color: theme.colorScheme.onSurface),
            ),
            daysOfWeekStyle: DaysOfWeekStyle(
              weekdayStyle: TextStyle(color: theme.colorScheme.onSurface),
              weekendStyle: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.7)),
            ),
            onDaySelected: (selectedDay, focusedDay) {
              if (!isSameDay(_selectedDay, selectedDay)) {
                setState(() {
                  _selectedDay = selectedDay;
                  _focusedDay = focusedDay;
                });
                _loadJournalForDay(selectedDay);
              }
            },
            onFormatChanged: (format) {
              if (_calendarFormat != format) {
                setState(() {
                  _calendarFormat = format;
                });
              }
            },
            onPageChanged: (focusedDay) {
              _focusedDay = focusedDay;
            },
          ),
          
          _buildUpcomingTasksStrip(theme),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Divider(color: theme.colorScheme.onSurface.withOpacity(0.1)),
          ),
          
          Expanded(
            child: selectedEvents.isEmpty && _selectedJournal == null
                ? Center(
                    child: Text(
                      'No events or journal for this day.',
                      style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.5)),
                    ),
                  )
                : SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (selectedEvents.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                            child: Text(
                              'DAY SCHEDULE',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.onSurface.withOpacity(0.5),
                                letterSpacing: 1.2,
                              ),
                            ),
                          ),
                          ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: selectedEvents.length,
                            itemBuilder: (context, index) {
                              final event = selectedEvents[index];
                              return InteractiveTaskItem(
                                event: event,
                                controller: _calendarController,
                              );
                            },
                          ),
                        ],
                        if (_selectedJournal != null)
                          GestureDetector(
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => JournalDetailPage(journal: _selectedJournal!),
                                ),
                              );
                            },
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
                              decoration: BoxDecoration(
                                color: theme.cardColor,
                                border: Border.all(color: theme.colorScheme.primary, width: 2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.all(12.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(Icons.menu_book, size: 16, color: theme.colorScheme.primary),
                                      const SizedBox(width: 8),
                                      Text(
                                        'DAILY JOURNAL',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: theme.colorScheme.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    _selectedJournal?.title.isEmpty ?? true ? 'Untitled' : _selectedJournal!.title,
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: theme.colorScheme.onSurface),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    _selectedJournal?.elements.isEmpty ?? true
                                        ? 'Empty journal'
                                        : '${_selectedJournal!.elements.length} element${_selectedJournal!.elements.length == 1 ? '' : 's'}',
                                    style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface.withOpacity(0.6)),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showCreateOptions,
        child: const Icon(Icons.add),
      ),
    );
  }

  void _showCreateOptions() {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: theme.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.event, color: theme.colorScheme.primary),
              title: Text('Add Event', style: TextStyle(color: theme.colorScheme.onSurface)),
              onTap: () {
                Navigator.pop(context);
                _showEventDialog();
              },
            ),
            ListTile(
              leading: Icon(Icons.menu_book_outlined, color: theme.colorScheme.secondary),
              title: Text('Create Journal', style: TextStyle(color: theme.colorScheme.onSurface)),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => JournalListPage(
                      initialDate: _selectedDay ?? DateTime.now(),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
