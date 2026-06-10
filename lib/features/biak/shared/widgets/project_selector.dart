import 'package:bms_desktop/core/services/transaction_service.dart';
import 'package:bms_desktop/core/utils/service_locator.dart';

import '../../../../core/models/models.dart';
import '../../../../core/services/project_service.dart';
import 'package:flutter/material.dart';

const Color _qboBorder = Color(0xFFD4D7DC);

class ProjectSelection extends StatefulWidget {
  const ProjectSelection({
    required this.partyId,
    required this.businessId,
    this.onChanged,
    this.initialProjectId,
    this.label,
    super.key,
  });
  final Function(Project? item)? onChanged;
  final String? partyId;
  final String businessId;
  final String? initialProjectId;
  final String? label;

  @override
  State<ProjectSelection> createState() => _ProjectSelectionState();
}

class _ProjectSelectionState extends State<ProjectSelection> {
  late Future<List<Project>> _fut;

  Project? _selected;

  @override
  void initState() {
    super.initState();
    _fut = _load();
  }

  Future<List<Project>> _load() async {
    if (widget.partyId == null) return [];
    final res = await sl<ProjectService>().listProjects(
      businessId: widget.businessId,
      partyId: widget.partyId,
    );
    final projectsList = res.$1;

    if (widget.initialProjectId != null) {
      _selected = projectsList.firstWhere((p) => p.id == widget.initialProjectId);
    }

    return projectsList;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _fut,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: const CircularProgressIndicator(),
            ),
          );
        }

        final data = snapshot.data ?? [];
        return Column(
          children: [
            if (widget.label != null) ...[
              Text(widget.label!),
              const SizedBox(height: 5),
            ],
            Container(
              height: 40,

              decoration: const BoxDecoration(
                border: Border(right: BorderSide(color: Color(0xFFE3E5E8))),
              ),
              child: SearchAnchor(
                // viewBackgroundColor: Colors.white,
                builder: (context, controller) {
                  if (_selected != null &&
                      controller.text.isEmpty &&
                      !controller.isOpen) {
                    controller.text = _selected!.name;
                  }
                  return SearchBar(
                    controller: controller,
                    // backgroundColor: WidgetStateProperty.all(Colors.white),
                    elevation: const WidgetStatePropertyAll(0),
                    shape: WidgetStatePropertyAll(
                      RoundedRectangleBorder(
                        side: const BorderSide(color: _qboBorder),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    padding: const WidgetStatePropertyAll(
                      EdgeInsets.symmetric(horizontal: 12),
                    ),
                    onTap: () => controller.openView(),
                    onChanged: (_) {
                      controller.openView();
                      if (controller.text.isEmpty) {
                        setState(() => _selected = null);
                      }
                    },
                    hintText: 'Choose a projects',
                  );
                },
                suggestionsBuilder: (context, controller) {
                  final query = controller.text.toLowerCase();
                  final matches = data
                      .where((p) => p.name.toLowerCase().contains(query))
                      .toList();
                  return matches.map(
                    (p) => ListTile(
                      title: Text(p.name),
                      onTap: () {
                        setState(() {
                          _selected = p;
                          controller.closeView(p.name);
                          widget.onChanged?.call(p);
                        });
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
