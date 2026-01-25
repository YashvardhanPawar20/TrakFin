import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';
import '../services/preferences_service.dart';
import '../repositories/capture_repository.dart';
import '../models/capture_event.dart';
import 'expense_history_screen.dart';

enum DateFilter { today, thisWeek, thisMonth, lastMonth, custom, all }

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final CaptureRepository _repository = CaptureRepository();
  final PreferencesService _prefs = PreferencesService();
  
  List<CaptureEvent> _allCaptures = [];
  List<CaptureEvent> _filteredCaptures = [];
  Map<String, double> _categoryTotals = {};
  Map<String, double> _paymentSourceTotals = {};
  double _totalSpent = 0;
  bool _isLoading = true;
  
  DateFilter _currentFilter = DateFilter.thisMonth;
  DateTime? _customStartDate;
  DateTime? _customEndDate;

  // Colors for pie chart
  final List<Color> _categoryColors = [
    const Color(0xFF00FFF7), // Cyan
    const Color(0xFFFF6B6B), // Red
    const Color(0xFF4ECDC4), // Teal
    const Color(0xFFFFE66D), // Yellow
    const Color(0xFFFF8B94), // Pink
    const Color(0xFFA8E6CF), // Green
    const Color(0xFFDDA0DD), // Plum
    const Color(0xFF87CEEB), // Sky Blue
    const Color(0xFFFFA07A), // Light Salmon
    const Color(0xFF98D8C8), // Mint
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    
    final captures = await _repository.getRecentCaptures();
    
    setState(() {
      _allCaptures = captures;
      _isLoading = false;
    });
    
    _applyFilter();
  }

  void _applyFilter() {
    final now = DateTime.now();
    DateTime startDate;
    DateTime endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
    
    switch (_currentFilter) {
      case DateFilter.today:
        startDate = DateTime(now.year, now.month, now.day);
        break;
      case DateFilter.thisWeek:
        startDate = now.subtract(Duration(days: now.weekday - 1));
        startDate = DateTime(startDate.year, startDate.month, startDate.day);
        break;
      case DateFilter.thisMonth:
        startDate = DateTime(now.year, now.month, 1);
        break;
      case DateFilter.lastMonth:
        startDate = DateTime(now.year, now.month - 1, 1);
        endDate = DateTime(now.year, now.month, 0, 23, 59, 59);
        break;
      case DateFilter.custom:
        if (_customStartDate != null && _customEndDate != null) {
          startDate = _customStartDate!;
          endDate = DateTime(_customEndDate!.year, _customEndDate!.month, _customEndDate!.day, 23, 59, 59);
        } else {
          startDate = DateTime(1970);
        }
        break;
      case DateFilter.all:
        startDate = DateTime(1970);
        endDate = DateTime(2100);
        break;
    }
    
    final filtered = _allCaptures.where((capture) {
      return capture.createdAt.isAfter(startDate.subtract(const Duration(seconds: 1))) &&
             capture.createdAt.isBefore(endDate.add(const Duration(seconds: 1)));
    }).toList();
    
    final Map<String, double> categoryTotals = {};
    final Map<String, double> paymentSourceTotals = {};
    double total = 0;
    
    for (final capture in filtered) {
      final category = capture.category ?? 'General';
      final paymentSource = capture.paymentSource ?? 'Cash';
      final amount = capture.amount ?? 0;
      categoryTotals[category] = (categoryTotals[category] ?? 0) + amount;
      paymentSourceTotals[paymentSource] = (paymentSourceTotals[paymentSource] ?? 0) + amount;
      total += amount;
    }
    
    setState(() {
      _filteredCaptures = filtered;
      _categoryTotals = categoryTotals;
      _paymentSourceTotals = paymentSourceTotals;
      _totalSpent = total;
    });
  }

  String _getFilterLabel() {
    switch (_currentFilter) {
      case DateFilter.today:
        return 'Today';
      case DateFilter.thisWeek:
        return 'This Week';
      case DateFilter.thisMonth:
        return DateFormat('MMMM yyyy').format(DateTime.now());
      case DateFilter.lastMonth:
        return DateFormat('MMMM yyyy').format(DateTime(DateTime.now().year, DateTime.now().month - 1));
      case DateFilter.custom:
        if (_customStartDate != null && _customEndDate != null) {
          return '${DateFormat('MMM d').format(_customStartDate!)} - ${DateFormat('MMM d').format(_customEndDate!)}';
        }
        return 'Custom Range';
      case DateFilter.all:
        return 'All Time';
    }
  }

  @override
  Widget build(BuildContext context) {
    final currencySymbol = PreferencesService.getSymbol(_prefs.currency);
    
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              color: TrakFinTheme.primary,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Date Filter
                  _buildDateFilter(),
                  
                  const SizedBox(height: 16),
                  
                  // Total Spent Card
                  _buildTotalSpentCard(currencySymbol),
                  
                  const SizedBox(height: 24),
                  
                  // Pie Chart Card
                  _buildPieChartCard(currencySymbol),
                  
                  const SizedBox(height: 24),
                  
                  // Category Table
                  _buildCategoryTable(currencySymbol),
                  
                  const SizedBox(height: 24),
                  
                  // View All Expenses Button
                  _buildViewAllButton(),
                  
                  const SizedBox(height: 16),
                ],
              ),
            ),
    );
  }

  Widget _buildDateFilter() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildFilterChip(DateFilter.today, 'Today'),
          const SizedBox(width: 8),
          _buildFilterChip(DateFilter.thisWeek, 'This Week'),
          const SizedBox(width: 8),
          _buildFilterChip(DateFilter.thisMonth, 'This Month'),
          const SizedBox(width: 8),
          _buildFilterChip(DateFilter.lastMonth, 'Last Month'),
          const SizedBox(width: 8),
          _buildFilterChip(DateFilter.all, 'All Time'),
          const SizedBox(width: 8),
          _buildCustomDateChip(),
        ],
      ),
    );
  }

  Widget _buildFilterChip(DateFilter filter, String label) {
    final isSelected = _currentFilter == filter;
    
    return GestureDetector(
      onTap: () {
        setState(() => _currentFilter = filter);
        _applyFilter();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? TrakFinTheme.primary : TrakFinTheme.getSurface(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? TrakFinTheme.primary : Colors.grey.shade700,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.black : TrakFinTheme.getTextSecondary(context),
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _buildCustomDateChip() {
    final isSelected = _currentFilter == DateFilter.custom;
    
    return GestureDetector(
      onTap: () => _showCustomDatePicker(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? TrakFinTheme.primary : TrakFinTheme.getSurface(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? TrakFinTheme.primary : Colors.grey.shade700,
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.date_range,
              color: isSelected ? Colors.black : TrakFinTheme.getTextSecondary(context),
              size: 16,
            ),
            const SizedBox(width: 6),
            Text(
              'Custom',
              style: TextStyle(
                color: isSelected ? Colors.black : TrakFinTheme.getTextSecondary(context),
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showCustomDatePicker() async {
    final now = DateTime.now();
    
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now,
      initialDateRange: DateTimeRange(
        start: _customStartDate ?? now.subtract(const Duration(days: 30)),
        end: _customEndDate ?? now,
      ),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: ColorScheme.dark(
              primary: TrakFinTheme.primary,
              surface: TrakFinTheme.getSurface(context),
            ),
          ),
          child: child!,
        );
      },
    );
    
    if (picked != null) {
      setState(() {
        _customStartDate = picked.start;
        _customEndDate = picked.end;
        _currentFilter = DateFilter.custom;
      });
      _applyFilter();
    }
  }

  Widget _buildTotalSpentCard(String currencySymbol) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            TrakFinTheme.primary.withValues(alpha: 0.2),
            TrakFinTheme.primary.withValues(alpha: 0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: TrakFinTheme.primary.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: TrakFinTheme.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.trending_up, color: Colors.black, size: 24),
              ),
              const SizedBox(width: 12),
              Text(
                'Total Spent',
                style: TextStyle(
                  color: TrakFinTheme.getTextSecondary(context),
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            '$currencySymbol${_formatAmount(_totalSpent)}',
            style: TextStyle(
              color: TrakFinTheme.getTextPrimary(context),
              fontSize: 36,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _getFilterLabel(),
            style: TextStyle(
              color: TrakFinTheme.getTextSecondary(context),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildStatChip(Icons.receipt_long, '${_filteredCaptures.length} expenses'),
              const SizedBox(width: 12),
              _buildStatChip(Icons.category, '${_categoryTotals.length} categories'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: TrakFinTheme.getSurface(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade700),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: TrakFinTheme.primary, size: 14),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: TrakFinTheme.getTextSecondary(context),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPieChartCard(String currencySymbol) {
    if (_paymentSourceTotals.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: TrakFinTheme.getSurface(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.grey.shade800),
        ),
        child: Column(
          children: [
            Icon(Icons.pie_chart_outline, size: 60, color: Colors.grey.shade600),
            const SizedBox(height: 16),
            Text(
              'No expenses in this period',
              style: TextStyle(color: TrakFinTheme.getTextSecondary(context)),
            ),
          ],
        ),
      );
    }
    
    final sortedSources = _paymentSourceTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: TrakFinTheme.getSurface(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade800),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.account_balance_wallet, color: TrakFinTheme.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'Payment Source Distribution',
                style: TextStyle(
                  color: TrakFinTheme.getTextPrimary(context),
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 200,
            child: PieChart(
              PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: 45,
                sections: sortedSources.asMap().entries.map((entry) {
                  final index = entry.key;
                  final source = entry.value.key;
                  final amount = entry.value.value;
                  final color = _categoryColors[index % _categoryColors.length];
                  
                  return PieChartSectionData(
                    value: amount,
                    title: '',
                    color: color,
                    radius: 50,
                    badgeWidget: index < 3 ? _buildBadge(source, color) : null,
                    badgePositionPercentageOffset: 1.3,
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 20),
          // Legend with amounts
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: sortedSources.asMap().entries.map((entry) {
              final index = entry.key;
              final source = entry.value.key;
              final amount = entry.value.value;
              final color = _categoryColors[index % _categoryColors.length];
              
              return _buildSourceLegendItem(source, amount, color, currencySymbol);
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSourceLegendItem(String source, double amount, Color color, String currencySymbol) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            source,
            style: TextStyle(
              color: TrakFinTheme.getTextPrimary(context),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$currencySymbol${_formatAmount(amount)}',
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBadge(String category, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        category.length > 6 ? '${category.substring(0, 6)}...' : category,
        style: const TextStyle(
          color: Colors.black,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildLegendItem(String category, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          category,
          style: TextStyle(
            color: TrakFinTheme.getTextSecondary(context),
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryTable(String currencySymbol) {
    if (_categoryTotals.isEmpty) return const SizedBox.shrink();
    
    final sortedCategories = _categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    
    return Container(
      decoration: BoxDecoration(
        color: TrakFinTheme.getSurface(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade800),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Category-wise Spending',
              style: TextStyle(
                color: TrakFinTheme.getTextPrimary(context),
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const Divider(height: 1, color: Colors.grey),
          // Table Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: Colors.grey.shade900,
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    'Category',
                    style: TextStyle(
                      color: TrakFinTheme.getTextSecondary(context),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'Amount',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: TrakFinTheme.getTextSecondary(context),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Table Rows
          ...sortedCategories.asMap().entries.map((entry) {
            final index = entry.key;
            final category = entry.value.key;
            final amount = entry.value.value;
            final isLast = index == sortedCategories.length - 1;
            final color = _categoryColors[index % _categoryColors.length];
            
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                border: !isLast
                    ? Border(bottom: BorderSide(color: Colors.grey.shade800.withValues(alpha: 0.5)))
                    : null,
              ),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: Text(
                      category,
                      style: TextStyle(
                        color: TrakFinTheme.getTextPrimary(context),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      '$currencySymbol${_formatAmount(amount)}',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: TrakFinTheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildViewAllButton() {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const ExpenseHistoryScreen()),
        ).then((_) => _loadData());
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: TrakFinTheme.getSurface(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: TrakFinTheme.primary.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history, color: TrakFinTheme.primary),
            const SizedBox(width: 10),
            Text(
              'View All Expenses',
              style: TextStyle(
                color: TrakFinTheme.primary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.arrow_forward_ios, color: TrakFinTheme.primary, size: 14),
          ],
        ),
      ),
    );
  }

  String _formatAmount(double amount) {
    if (amount >= 100000) {
      return '${(amount / 100000).toStringAsFixed(1)}L';
    } else if (amount >= 1000) {
      return '${(amount / 1000).toStringAsFixed(amount % 1000 == 0 ? 0 : 1)}K';
    }
    return amount.toStringAsFixed(0);
  }
}
