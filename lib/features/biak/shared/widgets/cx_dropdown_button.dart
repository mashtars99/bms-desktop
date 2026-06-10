import 'package:flutter/material.dart';

class CxDropdownButton<T> extends StatelessWidget {
  const CxDropdownButton({
    required this.items,
    this.initialValue,
    this.onChanged,
    this.label,
    this.onSaved,
    super.key,
  });

  final T? initialValue;
  final List<DropdownMenuItem<T>> items;
  final Function(T?)? onChanged;
  final Function(T?)? onSaved;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: .start,
      children: [
        if (label != null) ...[Text("Item Type"), SizedBox(height: 8)],
        DropdownButtonFormField<T>(
          initialValue: initialValue,

          items: items,
          onChanged: onChanged,
          onSaved: onSaved,
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.all(12),
            border: const OutlineInputBorder(
              borderSide: BorderSide(color: Colors.grey),
            ),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(color: Color(0xFFE3E5E8), width: 2),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(
                color: Theme.of(context).primaryColor,
                width: 2,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
