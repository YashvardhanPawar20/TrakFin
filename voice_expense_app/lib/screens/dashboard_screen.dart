import 'package:flutter/material.dart';
import '../repositories/capture_repository.dart';
import '../models/capture_event.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final CaptureRepository _repository = CaptureRepository();
  double _totalSpent = 0.0;
  Map<String, double> _categoryData = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final captures = await _repository.getRecentCaptures();
    double total = 0;
    Map<String, double> categories = {};

    for (var capture in captures) {
      if (capture.amount != null) {
        total += capture.amount!;
        final cat = capture.category ?? 'Uncategorized';
        categories[cat] = (categories[cat] ?? 0) + capture.amount!;
      }
    }

    setState(() {
      _totalSpent = total;
      _categoryData = categories;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                   // Budget Card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Theme.of(context).primaryColor, Theme.of(context).colorScheme.secondary],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                         BoxShadow(
                           color: Theme.of(context).primaryColor.withValues(alpha: 0.3),
                           blurRadius: 15,
                           offset: const Offset(0, 10),
                         )
                      ]
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("Total Spent", style: TextStyle(color: Colors.white70)),
                        const SizedBox(height: 5),
                        Text(
                          "\$${_totalSpent.toStringAsFixed(2)}",
                          style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 10),
                        LinearProgressIndicator(
                          value: _totalSpent / 3000, // Mock Budget 3000
                          backgroundColor: Colors.white24,
                          valueColor: const AlwaysStoppedAnimation(Colors.white),
                        ),
                        const SizedBox(height: 5),
                        const Text("Monthly Budget: \$3000", style: TextStyle(color: Colors.white70, fontSize: 12)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 30),
                  Text("Category Breakdown", style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 15),
                  Expanded(
                    child: _categoryData.isEmpty 
                      ? const Center(child: Text("No spending data yet"))
                      : ListView.builder(
                        itemCount: _categoryData.length,
                        itemBuilder: (context, index) {
                          final key = _categoryData.keys.elementAt(index);
                          final value = _categoryData[key]!;
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                              child: Text(key[0].toUpperCase()),
                            ),
                            title: Text(key),
                            trailing: Text("\$${value.toStringAsFixed(2)}"),
                          );
                        },
                      ),
                  ),
                ],
              ),
            ),
    );
  }
}
