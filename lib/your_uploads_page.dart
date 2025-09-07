import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class YourUploadsPage extends StatelessWidget {
  final String userId;
  const YourUploadsPage({required this.userId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Your Uploads')),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('matches_thirdeye')
            .where('userId', isEqualTo: userId)
            .where('status', whereIn: ['uploaded', 'reported'])
            .orderBy('date', descending: true)
            .orderBy('matchNumber')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No uploads yet.'));
          }

          final Map<String, List<QueryDocumentSnapshot>> grouped = {};
          for (var doc in snapshot.data!.docs) {
            final data = doc.data() as Map<String, dynamic>;
            final date = data['date'] ?? 'Unknown date';
            grouped.putIfAbsent(date, () => []).add(doc);
          }

          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: grouped.keys.length,
            itemBuilder: (context, index) {
              final dateKey = grouped.keys.elementAt(index);
              final matches = grouped[dateKey]!;

              DateTime? parsedDate;
              String headerText = dateKey;
              try {
                parsedDate = DateTime.parse(dateKey);
                headerText = DateFormat('EEEE, d MMMM').format(parsedDate);
              } catch (_) {}

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (index > 0) const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      headerText,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
                    ),
                  ),
                  ...matches.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final matchNumber = data['matchNumber'] ?? 'N/A';
                    final uploadedAt = data['uploadedAt'] ?? '';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: SizedBox(
                          width: 48,
                          child: Image.asset('assets/bgmi_logo.png'),
                        ),
                        title: Text('Match $matchNumber'),
                        subtitle: Text(uploadedAt),
                        trailing: const Icon(Icons.check_circle, color: Colors.green, size: 28),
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
