import 'package:flutter/material.dart';

class Field extends StatelessWidget {
  const Field({
    this.controller,
    this.onChanged,
    this.placeholder,
    this.maxLines,
    this.textAlign,
    this.readOnly,
    this.value,
    this.validator,
    this.label,
    this.onSaved,
    super.key,
  });
  final TextEditingController? controller;
  final Function(String? val)? onChanged;
  final String? Function(String? val)? validator;
  final String? placeholder;
  final int? maxLines;
  final TextAlign? textAlign;
  final bool? readOnly;
  final String? value;
  final String? label;
  final Function(String? value)? onSaved;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: .start,
      children: [
        if (label != null) ...[Text(label!), SizedBox(height: 8)],
        TextFormField(
          readOnly: readOnly ?? false,
          validator: validator ?? (_) => null,
          initialValue: controller == null ? value : null,
          controller: controller,
          onChanged: onChanged,
          onSaved: onSaved,
          maxLines: maxLines,
          textAlign: textAlign ?? TextAlign.left,
          decoration: InputDecoration(
            hintText: placeholder,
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
