import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  List<DateTime> _randomDates = [];
  List<Map<String, dynamic>> _history = [];
  final TextEditingController _countController = TextEditingController(
    text: '1',
  );
  String _selectedPreset = 'Custom';
  String _dateFormat = 'YYYY-MM-DD';

  final Set<int> _selectedWeekdays = {1, 2, 3, 4, 5, 6, 7};
  final Set<String> _excludedDateKeys = {};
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

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final start = DateTime.tryParse(prefs.getString('startDate') ?? '');
      final end = DateTime.tryParse(prefs.getString('endDate') ?? '');
      final weekdays = prefs
          .getStringList('selectedWeekdays')
          ?.map(int.tryParse)
          .whereType<int>()
          .where((day) => day >= 1 && day <= 7)
          .toSet();
      final preset = prefs.getString('selectedPreset');
      final count = prefs.getString('dateCount');
      final savedDateFormat = prefs.getString('dateFormat');
      final excludedDates = prefs.getStringList('excludedDates') ?? [];
      List<Map<String, dynamic>>? loadedHistory;
      final savedHistory = prefs.getString('generationHistory');
      if (savedHistory != null) {
        try {
          final decoded = jsonDecode(savedHistory);
          if (decoded is List) {
            loadedHistory = decoded
                .whereType<Map>()
                .map((entry) => Map<String, dynamic>.from(entry))
                .take(10)
                .toList();
          }
        } catch (_) {
          // Ignore malformed saved history.
        }
      }

      if (!mounted) return;
      setState(() {
        if (start != null) _startDate = DateUtils.dateOnly(start);
        if (end != null) _endDate = DateUtils.dateOnly(end);
        if (_startDate.isAfter(_endDate)) {
          _endDate = _startDate;
        }
        if (weekdays != null) {
          _selectedWeekdays
            ..clear()
            ..addAll(weekdays);
        }
        if (preset != null &&
            [
              'Custom',
              'This year',
              'Next year',
              'Last 30 days',
            ].contains(preset)) {
          _selectedPreset = preset;
        }
        if (count != null && int.tryParse(count) != null) {
          _countController.text = count;
        }
        if (loadedHistory != null) _history = loadedHistory;
        _excludedDateKeys
          ..clear()
          ..addAll(excludedDates.where((key) => DateTime.tryParse(key) != null));
        if ([
          'YYYY-MM-DD',
          'DD/MM/YYYY',
          'MM/DD/YYYY',
        ].contains(savedDateFormat)) {
          _dateFormat = savedDateFormat!;
        }
      });
    } catch (_) {
      // Settings may be unavailable in tests or before the plugin initializes.
    }
  }

  Future<void> _saveSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final weekdays = _selectedWeekdays.toList()..sort();
      await prefs.setString('startDate', _startDate.toIso8601String());
      await prefs.setString('endDate', _endDate.toIso8601String());
      await prefs.setString('selectedPreset', _selectedPreset);
      await prefs.setStringList(
        'selectedWeekdays',
        weekdays.map((day) => day.toString()).toList(),
      );
      await prefs.setString('dateCount', _countController.text);
      await prefs.setString('dateFormat', _dateFormat);
      final excludedDates = _excludedDateKeys.toList()..sort();
      await prefs.setStringList('excludedDates', excludedDates);
    } catch (_) {
      // Ignore settings errors so date generation remains usable.
    }
  }

  Future<void> _saveHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('generationHistory', jsonEncode(_history));
    } catch (_) {
      // Keep the app usable if local storage is unavailable.
    }
  }

  Future<void> _copyHistoryDates(List<String> dates) async {
    await Clipboard.setData(ClipboardData(text: dates.join('\n')));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Dates copied to clipboard.')));
  }

  Widget _historyCard(Map<String, dynamic> entry) {
    final dates =
        (entry['dates'] as List?)?.map((date) => date.toString()).toList() ??
        <String>[];
    final generatedAt = DateTime.tryParse(
      entry['generatedAt']?.toString() ?? '',
    );
    final timeLabel = generatedAt == null
        ? 'Time unavailable'
        : generatedAt.toLocal().toString().substring(0, 16);

    return Card(
      child: ListTile(
        title: Text('${dates.length} ${dates.length == 1 ? "date" : "dates"}'),
        subtitle: Text(timeLabel),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Copy this batch',
              icon: const Icon(Icons.copy),
              onPressed: dates.isEmpty ? null : () => _copyHistoryDates(dates),
            ),
            IconButton(
              tooltip: 'Delete this batch',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _deleteHistoryEntry(entry),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _countController.dispose();
    super.dispose();
  }

  void _setPreset(String preset) {
    final today = DateUtils.dateOnly(DateTime.now());

    setState(() {
      _selectedPreset = preset;
      _randomDates = [];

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
    _saveSettings();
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
      _randomDates = [];

      if (isStart) {
        _startDate = picked;
        if (_startDate.isAfter(_endDate)) _endDate = picked;
      } else {
        _endDate = picked;
        if (_endDate.isBefore(_startDate)) _startDate = picked;
      }
    });
    _saveSettings();
  }

  void _setWeekdayPreset(Set<int> weekdays) {
    setState(() {
      _selectedWeekdays
        ..clear()
        ..addAll(weekdays);
      _randomDates = [];
    });
    _saveSettings();
  }

  void _toggleWeekday(int weekday, bool selected) {
    setState(() {
      if (selected) {
        _selectedWeekdays.add(weekday);
      } else {
        _selectedWeekdays.remove(weekday);
      }
      _randomDates = [];
    });
    _saveSettings();
  }

  String _dateKey(DateTime date) =>
      DateUtils.dateOnly(date).toIso8601String().split('T').first;

  Future<void> _addExcludedDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );

    if (picked == null) return;

    setState(() {
      _excludedDateKeys.add(_dateKey(picked));
      _randomDates = [];
    });
    _saveSettings();
  }

  void _removeExcludedDate(String dateKey) {
    setState(() {
      _excludedDateKeys.remove(dateKey);
      _randomDates = [];
    });
    _saveSettings();
  }

  int _countEligibleDates() {
    var count = 0;
    var date = DateUtils.dateOnly(_startDate);
    final lastDate = DateUtils.dateOnly(_endDate);

    while (!date.isAfter(lastDate)) {
      if (_selectedWeekdays.contains(date.weekday) &&
          !_excludedDateKeys.contains(_dateKey(date))) {
        count++;
      }
      date = date.add(const Duration(days: 1));
    }

    return count;
  }

  void _generateDate() {
    final count = int.tryParse(_countController.text.trim());

    if (count == null || count < 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a quantity of at least 1.')),
      );
      return;
    }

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
      if (_selectedWeekdays.contains(date.weekday) &&
          !_excludedDateKeys.contains(_dateKey(date))) {
        candidates.add(date);
      }
      date = date.add(const Duration(days: 1));
    }

    if (candidates.length < count) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Only ${candidates.length} eligible dates are in this range.',
          ),
        ),
      );
      return;
    }

    candidates.shuffle(_random);
    final generated = candidates.take(count).toList();
    setState(() {
      _randomDates = generated;
      _history.insert(0, {
        'generatedAt': DateTime.now().toIso8601String(),
        'dates': generated.map(_formatDate).toList(),
      });
      if (_history.length > 10) _history.removeRange(10, _history.length);
    });
    _saveHistory();
  }

  Future<void> _copyDates() async {
    final text = _randomDates.map(_formatDate).join('\n');
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Dates copied to clipboard.')));
  }

  void _deleteHistoryEntry(Map<String, dynamic> entry) {
    setState(() => _history.remove(entry));
    _saveHistory();
  }

  void _clearHistory() {
    setState(_history.clear);
    _saveHistory();
  }

  String _formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return switch (_dateFormat) {
      'DD/MM/YYYY' => '$day/$month/$year',
      'MM/DD/YYYY' => '$month/$day/$year',
      _ => '$year-$month-$day',
    };
  }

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
                            _randomDates = [];
                          });
                          _saveSettings();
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
              DropdownButtonFormField<String>(
                initialValue: _dateFormat,
                decoration: const InputDecoration(
                  labelText: 'Date format',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'YYYY-MM-DD',
                    child: Text('YYYY-MM-DD (ISO)'),
                  ),
                  DropdownMenuItem(
                    value: 'DD/MM/YYYY',
                    child: Text('DD/MM/YYYY'),
                  ),
                  DropdownMenuItem(
                    value: 'MM/DD/YYYY',
                    child: Text('MM/DD/YYYY'),
                  ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _dateFormat = value);
                  _saveSettings();
                },
              ),
              const SizedBox(height: 16),
              Text(
                'Include weekdays',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 4,
                children: [
                  TextButton(
                    onPressed: () => _setWeekdayPreset({1, 2, 3, 4, 5}),
                    child: const Text('Weekdays'),
                  ),
                  TextButton(
                    onPressed: () => _setWeekdayPreset({6, 7}),
                    child: const Text('Weekends'),
                  ),
                  TextButton(
                    onPressed: () => _setWeekdayPreset({1, 2, 3, 4, 5, 6, 7}),
                    child: const Text('Every day'),
                  ),
                ],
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
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Exclude specific dates',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _addExcludedDate,
                icon: const Icon(Icons.event_busy),
                label: const Text('Add date to exclude'),
              ),
              if (_excludedDateKeys.isNotEmpty)
                Wrap(
                  spacing: 8,
                  children: (_excludedDateKeys.toList()..sort()).map((dateKey) {
                    final excludedDate = DateTime.parse(dateKey);
                    return InputChip(
                      label: Text(_formatDate(excludedDate)),
                      onDeleted: () => _removeExcludedDate(dateKey),
                    );
                  }).toList(),
                ),
              const SizedBox(height: 20),
              Semantics(
                liveRegion: true,
                child: Text(
                  'Eligible dates in range: ${_countEligibleDates()}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _countController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Number of dates',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => _saveSettings(),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _generateDate,
                icon: const Icon(Icons.shuffle),
                label: const Text('Generate random date'),
              ),
              const SizedBox(height: 24),
              if (_randomDates.isNotEmpty) ...[
                ..._randomDates.map(
                  (date) => Semantics(
                    liveRegion: true,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        _formatDate(date),
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _copyDates,
                  icon: const Icon(Icons.copy),
                  label: const Text('Copy results'),
                ),
              ],
              if (_history.isNotEmpty) ...[
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Recent generations',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    TextButton.icon(
                      onPressed: _clearHistory,
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Clear'),
                    ),
                  ],
                ),
                ..._history.map(_historyCard),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
