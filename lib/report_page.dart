import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'report_detail_page.dart';

class ReportPage extends StatefulWidget {
  final String userId;
  const ReportPage({super.key, required this.userId});

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  String _filter = "All";
  DateTime? _customDate;

  bool _matchesFilter(DateTime date) {
    final now = DateTime.now();

    switch (_filter) {
      case "Week":
        final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
        final endOfWeek = startOfWeek.add(const Duration(days: 6));
        return date.isAfter(startOfWeek.subtract(const Duration(days: 1))) &&
            date.isBefore(endOfWeek.add(const Duration(days: 1)));
      case "Month":
        return date.year == now.year && date.month == now.month;
      case "Year":
        return date.year == now.year;
      case "Custom":
        return _customDate != null &&
            date.year == _customDate!.year &&
            date.month == _customDate!.month &&
            date.day == _customDate!.day;
      default:
        return true;
    }
  }

  void _openFilterMenu() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                title: const Text("All Reports"),
                onTap: () => Navigator.pop(context, "All"),
              ),
              ListTile(
                title: const Text("This Week"),
                onTap: () => Navigator.pop(context, "Week"),
              ),
              ListTile(
                title: const Text("This Month"),
                onTap: () => Navigator.pop(context, "Month"),
              ),
              ListTile(
                title: const Text("This Year"),
                onTap: () => Navigator.pop(context, "Year"),
              ),
              ListTile(
                title: const Text("Custom Date"),
                onTap: () => Navigator.pop(context, "Custom"),
              ),
            ],
          ),
        );
      },
    );

    if (choice == "Custom") {
      final picked = await showDatePicker(
        context: context,
        initialDate: DateTime.now(),
        firstDate: DateTime(2023),
        lastDate: DateTime.now(),
      );
      if (picked != null) {
        setState(() {
          _filter = "Custom";
          _customDate = picked;
        });
      }
    } else if (choice != null) {
      setState(() {
        _filter = choice;
        _customDate = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Reports"),
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: _openFilterMenu,
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('matches_thirdeye')
            .where('userId', isEqualTo: widget.userId)
            .where('status', isEqualTo: 'reported')
            .orderBy('analysis_completed_at', descending: true)
            .orderBy('matchNumber')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text("No reports yet."));
          }

          // Group reports by analysis_completed_at date
          final groupedReports = <String, List<QueryDocumentSnapshot>>{};
          for (var doc in snapshot.data!.docs) {
            final data = doc.data() as Map<String, dynamic>;
            final completedAt = data['analysis_completed_at'] ?? '';
            String dateKey = 'Unknown date';

            try {
              final parsedDate = DateTime.parse(completedAt);
              if (!_matchesFilter(parsedDate)) continue;

              dateKey = DateFormat('yyyy-MM-dd').format(parsedDate);
              groupedReports.putIfAbsent(dateKey, () => []).add(doc);
            } catch (_) {}
          }

          if (groupedReports.isEmpty) {
            return const Center(child: Text("No reports match the filter."));
          }

          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: groupedReports.keys.length,
            itemBuilder: (context, index) {
              final dateKey = groupedReports.keys.elementAt(index);
              final reports = groupedReports[dateKey]!;

              String headerText = dateKey;
              try {
                final parsedDate = DateTime.parse(dateKey);
                headerText = DateFormat('EEEE, d MMMM').format(parsedDate);
              } catch (_) {}

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (index != 0) const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      headerText,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  ...reports.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final matchNumber = data['matchNumber'] ?? 'N/A';
                    final completedAt = data['analysis_completed_at'] ?? '';

                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: SizedBox(
                          width: 48,
                          child: Image.asset('assets/bgmi_logo.png'),
                        ),
                        title: Text('Match $matchNumber'),
                        trailing: ElevatedButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ReportDetailPage(
                                  report: data['analysis_report'] ?? '',
                                  matchNumber: matchNumber.toString(),
                                  date: DateTime.tryParse(completedAt) ??
                                      DateTime.now(),
                                ),
                              ),
                            );
                          },
                          child: const Text("View Report"),
                        ),
                      ),
                    );
                  }).toList(),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
