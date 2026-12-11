import 'dart:math';

import 'package:flutter/material.dart';

void main() {
  runApp(const RandomDateApp());
}

class RandomDateApp extends StatelessWidget {
  const RandomDateApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Random Date Generator',
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const RandomDatePage(),
    );
  }
}

class RandomDatePage extends StatefulWidget {
  const RandomDatePage({super.key});

  @override
  State<RandomDatePage> createState() => _RandomDatePageState();
}

class _RandomDatePageState extends State<RandomDatePage> {
  DateTime _startDate = DateTime(2000, 1, 1);
  DateTime _endDate = DateTime(2030, 12, 31);
  DateTime? _randomDate;
  String _selectedPreset = 'Custom';

  final Set<int> _selectedWeekdays = {1, 2, 3, 4, 5, 6, 7};
  final Random _random = Random();

  static const List<String> _weekdayNames = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  void _setPreset(String preset) {
    final today = DateUtils.dateOnly(DateTime.now());

    setState(() {
      _selectedPreset = preset;
      _randomDate = null;

      switch (preset) {
        case 'This year':
          _startDate = DateTime(today.year);
          _endDate = DateTime(today.year, 12, 31);
        case 'Next year':
          _startDate = DateTime(today.year + 1);
          _endDate = DateTime(today.year + 1, 12, 31);
        case 'Last 30 days':
          _startDate = today.subtract(const Duration(days: 29));
          _endDate = today;
      }
    });
  }

  Future<void> _chooseDate({required bool isStart}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _startDate : _endDate,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );

    if (picked == null) return;

    setState(() {
      _selectedPreset = 'Custom';
      _randomDate = null;

      if (isStart) {
        _startDate = picked;
        if (_startDate.isAfter(_endDate)) _endDate = picked;
      } else {
        _endDate = picked;
        if (_endDate.isBefore(_startDate)) _startDate = picked;
      }
    });
  }

  void _toggleWeekday(int weekday, bool selected) {
    setState(() {
      if (selected) {
        _selectedWeekdays.add(weekday);
      } else {
        _selectedWeekdays.remove(weekday);
      }
      _randomDate = null;
    });
  }

  void _generateDate() {
    if (_selectedWeekdays.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least one weekday.')),
      );
      return;
    }

    final candidates = <DateTime>[];
    var date = DateUtils.dateOnly(_startDate);
    final lastDate = DateUtils.dateOnly(_endDate);

    while (!date.isAfter(lastDate)) {
      if (_selectedWeekdays.contains(date.weekday)) {
        candidates.add(date);
      }
      date = date.add(const Duration(days: 1));
    }

    if (candidates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No selected weekdays fall within this date range.'),
        ),
      );
      return;
    }

    setState(() {
      _randomDate = candidates[_random.nextInt(candidates.length)];
    });
  }

  String _formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Random Date Generator')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Choose a date range',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [
                  for (final preset in [
                    'This year',
                    'Next year',
                    'Last 30 days',
                    'Custom',
                  ])
                    ChoiceChip(
                      label: Text(preset),
                      selected: _selectedPreset == preset,
                      onSelected: (_) {
                        if (preset == 'Custom') {
                          setState(() {
                            _selectedPreset = 'Custom';
                            _randomDate = null;
                          });
                        } else {
                          _setPreset(preset);
                        }
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              ListTile(
                title: const Text('Start date'),
                subtitle: Text(_formatDate(_startDate)),
                trailing: const Icon(Icons.calendar_month),
                onTap: () => _chooseDate(isStart: true),
              ),
              ListTile(
                title: const Text('End date'),
                subtitle: Text(_formatDate(_endDate)),
                trailing: const Icon(Icons.calendar_month),
                onTap: () => _chooseDate(isStart: false),
              ),
              const SizedBox(height: 16),
              Text(
                'Include weekdays',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                children: [
                  for (var i = 0; i < _weekdayNames.length; i++)
                    FilterChip(
                      label: Text(_weekdayNames[i]),
                      selected: _selectedWeekdays.contains(i + 1),
                      onSelected: (selected) => _toggleWeekday(i + 1, selected),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _generateDate,
                icon: const Icon(Icons.shuffle),
                label: const Text('Generate random date'),
              ),
              const SizedBox(height: 24),
              if (_randomDate != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _formatDate(_randomDate!),
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
