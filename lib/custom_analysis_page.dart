import 'package:flutter/material.dart';

class CustomAnalysisPage extends StatefulWidget {
  final String matchId;
  final Map<String, dynamic> matchData;
  final String userId;

  const CustomAnalysisPage({
    Key? key,
    required this.matchId,
    required this.matchData,
    required this.userId,
  }) : super(key: key);

  @override
  State<CustomAnalysisPage> createState() => _CustomAnalysisPageState();
}

class _CustomAnalysisPageState extends State<CustomAnalysisPage> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _playerNameController;
  late TextEditingController _teamMembersController;
  String? _selectedMap;
  String? _selectedRole;
  String? _selectedLanguage;
  bool _playerPov = true;
  bool _includeRawTimestamps = false;
  int _maxPages = 10;

  List<String> _focusAreas = [];
  final List<String> _allFocusAreas = [
    "aim",
    "rotations",
    "zone_control",
    "utility",
    "mid-game",
    "end-game",
  ];
  final List<String> _availableMaps = [
    "Erangel",
    "Miramar",
    "Sanhok",
    "Vikendi",
  ];
  final List<String> _availableRoles = [
    "IGL",
    "Entry",
    "Support",
    "Scout",
  ];

  final List<String> _availableLanguages = [
    "English",
    "Hindi",
  ];

  @override
  void initState() {
    super.initState();

    _playerNameController = TextEditingController(text: widget.matchData['player_name'] ?? '');
    _teamMembersController = TextEditingController();

    // Use values from matchData or defaults
    _selectedMap = widget.matchData['map_name'] != null &&
        _availableMaps.contains(widget.matchData['map_name'])
        ? widget.matchData['map_name']
        : _availableMaps.first;

    _selectedRole = widget.matchData['role'] != null &&
        _availableRoles.contains(widget.matchData['role'])
        ? widget.matchData['role']
        : _availableRoles.first;

    _selectedLanguage = widget.matchData['language_code'] == "hi"
        ? "Hindi"
        : "English";

    // Initialize focus areas if present
    if (widget.matchData['focus_areas'] is List) {
      _focusAreas = List<String>.from(widget.matchData['focus_areas']);
    }

    _playerPov = widget.matchData['player_pov'] ?? true;
    _includeRawTimestamps = widget.matchData['include_raw_timestamps'] ?? false;
    _maxPages = widget.matchData['max_pages'] ?? 10;
  }

  @override
  void dispose() {
    _playerNameController.dispose();
    _teamMembersController.dispose();
    super.dispose();
  }

  void _toggleFocusArea(String area) {
    setState(() {
      if (_focusAreas.contains(area)) {
        _focusAreas.remove(area);
      } else {
        _focusAreas.add(area);
      }
    });
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      final inputs = {
        "player_name": _playerNameController.text.trim(),
        "map_name": _selectedMap ?? "Erangel",
        "role": _selectedRole ?? "IGL",
        "team_members": _teamMembersController.text.isEmpty
            ? []
            : _teamMembersController.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
        "focus_areas": _focusAreas,
        "language_code": _selectedLanguage == "Hindi" ? "hi" : "en",
        "max_pages": _maxPages,
        "player_pov": _playerPov,
        "include_raw_timestamps": _includeRawTimestamps,
      };

      Navigator.of(context).pop(inputs);
    }
  }



  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Analyze Match"),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Player Name
                TextFormField(
                  controller: _playerNameController,
                  decoration: const InputDecoration(
                    labelText: "Player Name",
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) =>
                  value == null || value.trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 16),

                // Map Dropdown
                DropdownButtonFormField<String>(
                  value: _selectedMap,
                  items: _availableMaps
                      .map((map) =>
                      DropdownMenuItem(value: map, child: Text(map)))
                      .toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedMap = value;
                    });
                  },
                  decoration: const InputDecoration(
                    labelText: "Map",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),

                // Role Dropdown
                DropdownButtonFormField<String>(
                  value: _selectedRole,
                  items: _availableRoles
                      .map((role) =>
                      DropdownMenuItem(value: role, child: Text(role)))
                      .toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedRole = value;
                    });
                  },
                  decoration: const InputDecoration(
                    labelText: "Role",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),

                // Team Members TextField
                TextFormField(
                  controller: _teamMembersController,
                  decoration: const InputDecoration(
                    labelText: "Team Members (comma separated, optional)",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),

                // Focus Areas with checkboxes
                const Text(
                  "Focus Areas",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                Wrap(
                  spacing: 6,
                  children: _allFocusAreas
                      .map((area) => FilterChip(
                    selected: _focusAreas.contains(area),
                    label: Text(area.replaceAll('_', ' ')),
                    onSelected: (_) => _toggleFocusArea(area),
                  ))
                      .toList(),
                ),
                const SizedBox(height: 16),

                // Language Dropdown
                DropdownButtonFormField<String>(
                  value: _selectedLanguage,
                  items: _availableLanguages
                      .map((lang) =>
                      DropdownMenuItem(value: lang, child: Text(lang)))
                      .toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedLanguage = value;
                    });
                  },
                  decoration: const InputDecoration(
                    labelText: 'Report Language',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),

                // Max Pages
                TextFormField(
                  initialValue: _maxPages.toString(),
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Max Pages (default 10)',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) {
                    final parsed = int.tryParse(value);
                    if (parsed != null && parsed > 0) {
                      _maxPages = parsed;
                    }
                  },
                ),
                const SizedBox(height: 16),

                // Player POV Checkbox
                Row(
                  children: [
                    Checkbox(
                        value: _playerPov,
                        onChanged: (value) {
                          setState(() {
                            _playerPov = value ?? true;
                          });
                        }),
                    const Text("Gameplay has player's POV"),
                  ],
                ),

                // Include Raw Timestamps Checkbox
                Row(
                  children: [
                    Checkbox(
                        value: _includeRawTimestamps,
                        onChanged: (value) {
                          setState(() {
                            _includeRawTimestamps = value ?? false;
                          });
                        }),
                    const Text("Include raw timestamp section (appendix)"),
                  ],
                ),

                const SizedBox(height: 24),

                // Submit Button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _submit,
                    child: const Text(
                      "Start Analysis",
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
