import '../../../../core/models/item.dart';
import '../../cubits/items_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

const Color _qboBorder = Color(0xFFD4D7DC);

class ItemSelection extends StatefulWidget {
  const ItemSelection({
    this.onChanged,
    this.initialItemId,
    this.itemFilter,
    super.key,
  });
  final Function(Item? item)? onChanged;
  final bool Function(Item)? itemFilter;
  final String? initialItemId;

  @override
  State<ItemSelection> createState() => _ItemSelectionState();
}

class _ItemSelectionState extends State<ItemSelection> {
  late Future<List<Item>> _fut;

  Item? _selected;

  @override
  void initState() {
    super.initState();
    _fut = _load();
  }

  Future<List<Item>> _load() async {
    final res = context.read<ItemsCubit>();
    if (widget.initialItemId != null) {
      _selected = res.items.firstWhere((i) => i.id == widget.initialItemId);
    }
    return res.items;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _fut,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return SizedBox(
            width: 20,
            height: 20,
            child: const CircularProgressIndicator(),
          );
        }

        final data = snapshot.data ?? [];
        return Container(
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
                hintText: 'Choose a item',
              );
            },
            suggestionsBuilder: (context, controller) {
              final query = controller.text.toLowerCase();
              final matches = data
                  .where(
                    (p) => widget.itemFilter == null || widget.itemFilter!(p),
                  )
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
        );
      },
    );
  }
}
