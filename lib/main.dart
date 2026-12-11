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

  final Random _random = Random();

  Future<void> _chooseDate({required bool isStart}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _startDate : _endDate,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );

    if (picked == null) return;

    setState(() {
      if (isStart) {
        _startDate = picked;
        if (_startDate.isAfter(_endDate)) _endDate = picked;
      } else {
        _endDate = picked;
        if (_endDate.isBefore(_startDate)) _startDate = picked;
      }
      _randomDate = null;
    });
  }

  void _generateDate() {
    final firstDay = DateUtils.dateOnly(_startDate).millisecondsSinceEpoch;
    final lastDay = DateUtils.dateOnly(_endDate).millisecondsSinceEpoch;
    final dayCount = (lastDay - firstDay) ~/ Duration.millisecondsPerDay + 1;
    final offset = _random.nextInt(dayCount);

    setState(() {
      _randomDate = DateTime.fromMillisecondsSinceEpoch(
        firstDay + offset * Duration.millisecondsPerDay,
      );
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
              const SizedBox(height: 20),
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
              const SizedBox(height: 24),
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
