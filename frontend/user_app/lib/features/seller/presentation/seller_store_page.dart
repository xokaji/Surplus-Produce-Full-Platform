// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../data/seller_repository.dart';

class SellerStorePage extends StatefulWidget {
  const SellerStorePage({super.key});

  @override
  State<SellerStorePage> createState() => _SellerStorePageState();
}

class _SellerStorePageState extends State<SellerStorePage> {
  final _formKey = GlobalKey<FormState>();
  final _storeNameController = TextEditingController();
  final _businessDetailsController = TextEditingController();
  final _sellerRepository = SellerRepository();

  bool _creating = false;

  Future<void> _createStore() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _creating = true);

    try {
      await _sellerRepository.createStore(
        storeName: _storeNameController.text.trim(),
        businessDetails: _businessDetailsController.text.trim(),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Store created with pending status. Wait for admin approval.'),
        ),
      );
      context.go('/dashboard/buyer');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Create store failed: $e')));
    } finally {
      if (mounted) {
        setState(() => _creating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Seller Store')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _storeNameController,
                decoration: const InputDecoration(labelText: 'Store Name'),
                validator: (value) =>
                    value == null || value.isEmpty ? 'Enter store name' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _businessDetailsController,
                decoration: const InputDecoration(labelText: 'Business Details'),
                validator: (value) => value == null || value.isEmpty
                    ? 'Enter business details'
                    : null,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _creating ? null : _createStore,
                  child: _creating
                      ? const CircularProgressIndicator()
                      : const Text('Create Store'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
