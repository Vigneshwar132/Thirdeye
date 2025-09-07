import 'package:flutter/material.dart';

class ReportDetailPage extends StatelessWidget {
  final String report;
  final String matchNumber;
  final DateTime date;

  const ReportDetailPage({
    super.key,
    required this.report,
    required this.matchNumber,
    required this.date,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Report - Match $matchNumber")),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Text(
            report,
            style: const TextStyle(fontSize: 16, height: 1.5),
          ),
        ),
      ),
    );
  }
}
