import 'package:flutter/material.dart';
import '../../../models/event_model.dart';
import 'package:intl/intl.dart';

class EventDialog extends StatefulWidget {
  final DateTime selectedDate;
  final Event? eventToEdit;

  const EventDialog({
    super.key,
    required this.selectedDate,
    this.eventToEdit,
  });

  @override
  State<EventDialog> createState() => _EventDialogState();
}

class _EventDialogState extends State<EventDialog> {
  late TextEditingController _titleController;
  DateTime? _reminderTime;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(
      text: widget.eventToEdit?.title ?? '',
    );
    _reminderTime = widget.eventToEdit?.reminderTime;
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  void _pickTime() async {
    final TimeOfDay? time = await showTimePicker(
      context: context,
      initialTime: _reminderTime != null 
          ? TimeOfDay.fromDateTime(_reminderTime!)
          : TimeOfDay.now(),
    );

    if (time != null) {
      setState(() {
        _reminderTime = DateTime(
          widget.selectedDate.year,
          widget.selectedDate.month,
          widget.selectedDate.day,
          time.hour,
          time.minute,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEditing = widget.eventToEdit != null;

    return AlertDialog(
      backgroundColor: theme.cardColor,
      surfaceTintColor: Colors.transparent,
      title: Text(
        isEditing ? 'Edit Event' : 'New Event',
        style: TextStyle(fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              DateFormat('MMMM d, yyyy').format(widget.selectedDate),
              style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.6), fontSize: 14),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _titleController,
              style: TextStyle(color: theme.colorScheme.onSurface),
              decoration: InputDecoration(
                labelText: 'Event Title',
                border: const OutlineInputBorder(),
                focusedBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: theme.colorScheme.primary),
                ),
                labelStyle: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.6)),
              ),
              cursorColor: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Reminder Time', style: TextStyle(color: theme.colorScheme.onSurface)),
              subtitle: Text(
                _reminderTime != null ? DateFormat('h:mm a').format(_reminderTime!) : 'None',
                style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.6)),
              ),
              trailing: Icon(Icons.access_time, color: theme.colorScheme.onSurface),
              onTap: _pickTime,
            ),
            if (!isEditing) ...[
              const Divider(height: 32),
              OutlinedButton.icon(
                onPressed: () {
                  // Placeholder for Journal Module
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Journal Module coming soon!')),
                  );
                },
                icon: Icon(Icons.edit_document, color: theme.colorScheme.onSurface),
                label: Text('Create Journal Instead', style: TextStyle(color: theme.colorScheme.onSurface)),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: theme.colorScheme.onSurface.withOpacity(0.1)),
                  minimumSize: const Size.fromHeight(40),
                ),
              ),
            ]
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel', style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.6))),
        ),
        ElevatedButton(
          onPressed: () {
            if (_titleController.text.trim().isEmpty) return;
            Navigator.pop(context, {
              'title': _titleController.text.trim(),
              'reminderTime': _reminderTime,
            });
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: theme.colorScheme.primary,
            foregroundColor: Colors.white,
          ),
          child: Text(isEditing ? 'Save' : 'Create'),
        ),
      ],
    );
  }
}
