import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';
import '../services/preferences_service.dart';
import '../repositories/capture_repository.dart';
import '../models/capture_event.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  final CaptureRepository _repository = CaptureRepository();
  
  DateTime _selectedMonth = DateTime.now();
  DateTime? _selectedDate;
  Map<String, double> _dailyExpenses = {};
  List<CaptureEvent> _allCaptures = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadExpenses();
  }

  Future<void> _loadExpenses() async {
    setState(() => _isLoading = true);
    
    final captures = await _repository.getRecentCaptures();
    final Map<String, double> dailyTotals = {};
    
    for (final capture in captures) {
      final dateKey = DateFormat('yyyy-MM-dd').format(capture.createdAt);
      dailyTotals[dateKey] = (dailyTotals[dateKey] ?? 0) + (capture.amount ?? 0);
    }
    
    setState(() {
      _allCaptures = captures;
      _dailyExpenses = dailyTotals;
      _isLoading = false;
    });
  }

  void _previousMonth() {
    setState(() {
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1);
      _selectedDate = null;
    });
  }

  void _nextMonth() {
    setState(() {
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1);
      _selectedDate = null;
    });
  }

  void _showMonthYearPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: TrakFinTheme.getSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => _buildMonthYearPicker(),
    );
  }

  Widget _buildMonthYearPicker() {
    return Container(
      padding: const EdgeInsets.all(20),
      height: 400,
      child: Column(
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade600,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Select Month & Year',
            style: TextStyle(
              color: TrakFinTheme.getTextPrimary(context),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),
          // Year Row
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: () {
                  setState(() {
                    _selectedMonth = DateTime(_selectedMonth.year - 1, _selectedMonth.month);
                  });
                  Navigator.pop(context);
                },
                icon: Icon(Icons.chevron_left, color: TrakFinTheme.primary),
              ),
              Text(
                '${_selectedMonth.year}',
                style: TextStyle(
                  color: TrakFinTheme.getTextPrimary(context),
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              IconButton(
                onPressed: () {
                  setState(() {
                    _selectedMonth = DateTime(_selectedMonth.year + 1, _selectedMonth.month);
                  });
                  Navigator.pop(context);
                },
                icon: Icon(Icons.chevron_right, color: TrakFinTheme.primary),
              ),
            ],
          ),
          const SizedBox(height: 20),
          // Months Grid
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                childAspectRatio: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              itemCount: 12,
              itemBuilder: (context, index) {
                final isSelected = _selectedMonth.month == index + 1;
                final monthName = DateFormat('MMM').format(DateTime(2024, index + 1));
                
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedMonth = DateTime(_selectedMonth.year, index + 1);
                      _selectedDate = null;
                    });
                    Navigator.pop(context);
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: isSelected ? TrakFinTheme.primary : TrakFinTheme.getSurface(context),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? TrakFinTheme.primary : Colors.grey.shade700,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      monthName,
                      style: TextStyle(
                        color: isSelected ? Colors.black : TrakFinTheme.getTextPrimary(context),
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  List<CaptureEvent> _getExpensesForDate(DateTime date) {
    return _allCaptures.where((capture) {
      return capture.createdAt.year == date.year &&
             capture.createdAt.month == date.month &&
             capture.createdAt.day == date.day;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final currencySymbol = PreferencesService.getSymbol(PreferencesService().currency);
    
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Month/Year Header
                _buildHeader(),
                
                // Weekday Labels
                _buildWeekdayLabels(),
                
                // Calendar Grid
                Expanded(
                  child: _buildCalendarGrid(currencySymbol),
                ),
                
                // Selected Day Details
                if (_selectedDate != null)
                  _buildSelectedDateDetails(currencySymbol),
              ],
            ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            onPressed: _previousMonth,
            icon: Icon(Icons.chevron_left, color: TrakFinTheme.primary, size: 28),
          ),
          GestureDetector(
            onTap: _showMonthYearPicker,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: TrakFinTheme.getSurface(context),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Text(
                    DateFormat('MMMM yyyy').format(_selectedMonth),
                    style: TextStyle(
                      color: TrakFinTheme.getTextPrimary(context),
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.expand_more, color: TrakFinTheme.primary),
                ],
              ),
            ),
          ),
          IconButton(
            onPressed: _nextMonth,
            icon: Icon(Icons.chevron_right, color: TrakFinTheme.primary, size: 28),
          ),
        ],
      ),
    );
  }

  Widget _buildWeekdayLabels() {
    const weekdays = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: weekdays.map((day) {
          return Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              alignment: Alignment.center,
              child: Text(
                day,
                style: TextStyle(
                  color: TrakFinTheme.getTextSecondary(context),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildCalendarGrid(String currencySymbol) {
    final firstDayOfMonth = DateTime(_selectedMonth.year, _selectedMonth.month, 1);
    final lastDayOfMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0);
    final startingWeekday = firstDayOfMonth.weekday % 7; // 0 = Sunday
    final daysInMonth = lastDayOfMonth.day;
    
    final totalCells = startingWeekday + daysInMonth;
    final rows = (totalCells / 7).ceil();
    
    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        childAspectRatio: 0.7,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
      ),
      itemCount: rows * 7,
      itemBuilder: (context, index) {
        final dayNumber = index - startingWeekday + 1;
        
        if (dayNumber < 1 || dayNumber > daysInMonth) {
          return const SizedBox.shrink();
        }
        
        final date = DateTime(_selectedMonth.year, _selectedMonth.month, dayNumber);
        final dateKey = DateFormat('yyyy-MM-dd').format(date);
        final dayExpense = _dailyExpenses[dateKey] ?? 0;
        final isToday = _isToday(date);
        final isSelected = _selectedDate != null &&
            _selectedDate!.year == date.year &&
            _selectedDate!.month == date.month &&
            _selectedDate!.day == date.day;
        
        return GestureDetector(
          onTap: () {
            setState(() {
              _selectedDate = date;
            });
          },
          child: Container(
            decoration: BoxDecoration(
              color: isSelected
                  ? TrakFinTheme.primary.withValues(alpha: 0.2)
                  : isToday
                      ? TrakFinTheme.primary.withValues(alpha: 0.1)
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              border: isToday
                  ? Border.all(color: TrakFinTheme.primary, width: 2)
                  : isSelected
                      ? Border.all(color: TrakFinTheme.primary)
                      : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$dayNumber',
                  style: TextStyle(
                    color: isToday ? TrakFinTheme.primary : TrakFinTheme.getTextPrimary(context),
                    fontWeight: isToday || isSelected ? FontWeight.bold : FontWeight.normal,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 2),
                if (dayExpense > 0)
                  Text(
                    '$currencySymbol${_formatAmount(dayExpense)}',
                    style: TextStyle(
                      color: Colors.redAccent.shade200,
                      fontSize: 9,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year && date.month == now.month && date.day == now.day;
  }

  String _formatAmount(double amount) {
    if (amount >= 1000) {
      return '${(amount / 1000).toStringAsFixed(1)}k';
    }
    return amount.toStringAsFixed(0);
  }

  Widget _buildSelectedDateDetails(String currencySymbol) {
    final expenses = _getExpensesForDate(_selectedDate!);
    final total = expenses.fold<double>(0, (sum, e) => sum + (e.amount ?? 0));
    
    return Container(
      constraints: const BoxConstraints(maxHeight: 200),
      decoration: BoxDecoration(
        color: TrakFinTheme.getSurface(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade600,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Text(
                  DateFormat('EEEE, MMM d').format(_selectedDate!),
                  style: TextStyle(
                    color: TrakFinTheme.getTextPrimary(context),
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                Text(
                  'Total: $currencySymbol${total.toStringAsFixed(0)}',
                  style: TextStyle(
                    color: TrakFinTheme.primary,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          if (expenses.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Text(
                'No expenses on this day',
                style: TextStyle(color: TrakFinTheme.getTextSecondary(context)),
              ),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.only(left: 16, right: 16, bottom: 16),
                itemCount: expenses.length,
                itemBuilder: (context, index) {
                  final expense = expenses[index];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: TrakFinTheme.background,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            expense.rawText ?? 'Expense',
                            style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          '$currencySymbol${expense.amount?.toStringAsFixed(0) ?? '0'}',
                          style: TextStyle(
                            color: TrakFinTheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
