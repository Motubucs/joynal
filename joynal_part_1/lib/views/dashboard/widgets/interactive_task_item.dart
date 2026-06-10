import 'package:flutter/material.dart';
import '../../../models/event_model.dart';
import '../../../controllers/calendar_controller.dart';
import 'package:intl/intl.dart';

class InteractiveTaskItem extends StatefulWidget {
  final Event event;
  final CalendarController controller;
  final VoidCallback? onCompleted;
  final VoidCallback? onDeleted;

  const InteractiveTaskItem({
    super.key,
    required this.event,
    required this.controller,
    this.onCompleted,
    this.onDeleted,
  });

  @override
  State<InteractiveTaskItem> createState() => _InteractiveTaskItemState();
}

class _InteractiveTaskItemState extends State<InteractiveTaskItem> with TickerProviderStateMixin {
  bool _showMenu = false;
  bool _isDisappearing = false;
  late AnimationController _disappearController;
  late Animation<double> _disappearAnimation;

  @override
  void initState() {
    super.initState();
    _disappearController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _disappearAnimation = CurvedAnimation(
      parent: _disappearController,
      curve: Curves.easeIn,
    );
  }

  @override
  void dispose() {
    _disappearController.dispose();
    super.dispose();
  }

  void _handleComplete() async {
    setState(() {
      _isDisappearing = true;
    });
    widget.onCompleted?.call();
    await _disappearController.forward();
    widget.controller.markEventCompleted(widget.event.id);
  }

  void _handleDelete() async {
    setState(() {
      _isDisappearing = true;
    });
    widget.onDeleted?.call();
    await _disappearController.forward();
    widget.controller.deleteEvent(widget.event.id);
  }

  @override
  Widget build(BuildContext context) {
    return SizeTransition(
      sizeFactor: ReverseAnimation(_disappearAnimation),
      child: FadeTransition(
        opacity: ReverseAnimation(_disappearAnimation),
        child: GestureDetector(
          onTap: () {
            if (!_showMenu && !_isDisappearing) {
              setState(() {
                _showMenu = true;
              });
            }
          },
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (Widget child, Animation<double> animation) {
              return SizeTransition(
                sizeFactor: animation,
                axisAlignment: 0.0,
                child: FadeTransition(opacity: animation, child: child),
              );
            },
            child: _showMenu ? _buildMenuState() : _buildNormalState(),
          ),
        ),
      ),
    );
  }

  Widget _buildNormalState() {
    final theme = Theme.of(context);
    return Container(
      key: const ValueKey('normal'),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: widget.event.isCompleted ? theme.scaffoldBackgroundColor : theme.colorScheme.primary,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            offset: const Offset(0, 4),
            blurRadius: 10,
          ),
        ],
        border: Border.all(
          color: widget.event.isCompleted ? theme.colorScheme.onSurface.withOpacity(0.2) : Colors.transparent,
        )
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: widget.event.isCompleted ? theme.colorScheme.onSurface.withOpacity(0.1) : Colors.white.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(
              widget.event.isCompleted ? Icons.check_circle : Icons.event,
              color: widget.event.isCompleted ? Colors.green : Colors.white,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.event.title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    decoration: widget.event.isCompleted ? TextDecoration.lineThrough : null,
                    color: widget.event.isCompleted ? theme.colorScheme.onSurface.withOpacity(0.5) : Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  DateFormat('MMM dd, yyyy - hh:mm a').format(widget.event.date),
                  style: TextStyle(
                    fontSize: 12,
                    color: widget.event.isCompleted ? theme.colorScheme.onSurface.withOpacity(0.5) : Colors.white70,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuState() {
    final theme = Theme.of(context);
    return Container(
      key: const ValueKey('menu'),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      height: 72, // Match approximate height of normal state
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            offset: const Offset(0, 4),
            blurRadius: 10,
          ),
        ],
        color: theme.cardColor,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          if (!widget.event.isCompleted) // Only show complete button if not already completed
            Expanded(
              child: GestureDetector(
                onTap: _handleComplete,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.green,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Center(
                    child: Icon(Icons.check, color: Colors.white, size: 30),
                  ),
                ),
              ),
            ),
          if (!widget.event.isCompleted) const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              onTap: _handleDelete,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Center(
                  child: Icon(Icons.delete, color: Colors.white, size: 30),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _showMenu = false;
                });
              },
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.grey[400],
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Center(
                  child: Icon(Icons.arrow_back, color: Colors.white, size: 30),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
