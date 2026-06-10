import '../../../../core/models/party.dart';

import '../../cubits/parties_cubit.dart';
import '../../cubits/parties_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

const Color _qboBorder = Color(0xFFD4D7DC);

class PartySelection extends StatefulWidget {
  const PartySelection({
    this.onChanged,
    this.initialPartyId,
    this.partyTypeFilter = "both",
    this.label,
    super.key,
  });
  final Function(Party? item)? onChanged;
  final String? initialPartyId;
  final String partyTypeFilter;
  final String? label;

  @override
  State<PartySelection> createState() => _PartySelectionState();
}

class _PartySelectionState extends State<PartySelection> {
  Party? _selected;
  bool _initialized = false;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PartiesCubit, PartiesState>(
      builder: (context, state) {
        final isLoading = state is PartiesLoading || state is PartiesInitial;
        if (isLoading) {
          return const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(),
          );
        }

        final res = context.read<PartiesCubit>();
        List<Party> data;
        if (widget.partyTypeFilter == 'both' ||
            widget.partyTypeFilter.isEmpty) {
          data = res.parties;
        } else {
          data = res.parties.where((p) {
            return p.partyType == widget.partyTypeFilter ||
                p.partyType == 'both';
          }).toList();
        }

        if (!_initialized) {
          _initialized = true;
          if (widget.initialPartyId != null) {
            final match = res.parties.where(
              (p) => p.id == widget.initialPartyId,
            );
            if (match.isNotEmpty) _selected = match.first;
          }
        }

        return Column(
          crossAxisAlignment: .start,
          children: [
            if (widget.label != null) ...[
              Text(widget.label!),
              SizedBox(height: 5),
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
                    hintText: 'Choose a ${widget.partyTypeFilter}',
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
