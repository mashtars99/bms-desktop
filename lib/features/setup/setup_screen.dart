/// Setup wizard — creates the initial business on first run.
///
/// Shown when no business exists in the local database.
/// Collects business name, currency, and category, then creates
/// the business row along with default settings.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/service_locator.dart';
import '../../core/services/business_service.dart';

/// Full-screen setup wizard for first-time desktop configuration.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _emailController = TextEditingController();

  String _currency = 'PKR';
  String? _category;
  bool _isLoading = false;

  // Common currencies for the dropdown.
  static const _currencies = ['PKR', 'USD', 'EUR', 'GBP', 'AED', 'SAR', 'INR'];

  @override
  void initState() {
    super.initState();
    // Check if a business already exists — if so, skip to BIAK.
    _checkExistingBusiness();
  }

  Future<void> _checkExistingBusiness() async {
    final business = await sl<BusinessService>().getBusiness();
    if (business != null && mounted) {
      context.go('/biak');
    }
  }

  Future<void> _createBusiness() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      await sl<BusinessService>().createBusiness(
        name: _nameController.text.trim(),
        currency: _currency,
        category: _category,
        phone: _phoneController.text.trim().isEmpty
            ? null
            : _phoneController.text.trim(),
        address: _addressController.text.trim().isEmpty
            ? null
            : _addressController.text.trim(),
        email: _emailController.text.trim().isEmpty
            ? null
            : _emailController.text.trim(),
      );

      if (mounted) context.go('/biak');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(48),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Header ──────────────────────────────────────
                Text(
                  'Welcome to BMS Desktop',
                  style: textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Set up your business to get started',
                  style: textTheme.bodyLarge?.copyWith(
                    color: AppColors.textMuted,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 40),

                // ── Form ────────────────────────────────────────
                Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Business name (required).
                      TextFormField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Business Name *',
                          hintText: 'e.g. My Shop',
                        ),
                        textCapitalization: TextCapitalization.words,
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Business name is required';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // Currency dropdown.
                      DropdownButtonFormField<String>(
                        initialValue: _currency,
                        decoration: const InputDecoration(
                          labelText: 'Currency',
                        ),
                        items: _currencies.map((c) => DropdownMenuItem(
                          value: c,
                          child: Text(c),
                        )).toList(),
                        onChanged: (v) => setState(() => _currency = v ?? 'PKR'),
                      ),
                      const SizedBox(height: 16),

                      // Category (optional).
                      TextFormField(
                        initialValue: _category,
                        decoration: const InputDecoration(
                          labelText: 'Category (optional)',
                          hintText: 'e.g. Retail, Wholesale',
                        ),
                        onChanged: (v) => _category = v.trim().isEmpty ? null : v.trim(),
                      ),
                      const SizedBox(height: 16),

                      // Phone (optional).
                      TextFormField(
                        controller: _phoneController,
                        decoration: const InputDecoration(
                          labelText: 'Phone (optional)',
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Address (optional).
                      TextFormField(
                        controller: _addressController,
                        decoration: const InputDecoration(
                          labelText: 'Address (optional)',
                        ),
                        maxLines: 2,
                      ),
                      const SizedBox(height: 16),

                      // Email (optional).
                      TextFormField(
                        controller: _emailController,
                        decoration: const InputDecoration(
                          labelText: 'Email (optional)',
                        ),
                        keyboardType: TextInputType.emailAddress,
                      ),
                      const SizedBox(height: 32),

                      // Submit button.
                      ElevatedButton(
                        onPressed: _isLoading ? null : _createBusiness,
                        child: _isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Create Business'),
                      ),
                    ],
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
