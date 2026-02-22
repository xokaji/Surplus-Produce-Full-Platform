import 'package:flutter/material.dart';
import '../../../../core/ui/app_spacing.dart';
import '../../../../core/ui/premium_widgets.dart';

class OrdersTab extends StatelessWidget {
  const OrdersTab({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: pagePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PremiumSectionTitle(
              title: 'Orders',
              subtitle: 'Track active and completed purchases',
            ),
            const SizedBox(height: AppSpacing.lg),
            const PremiumSurfaceCard(
              child: SizedBox(
                width: double.infinity,
                height: 180,
                child: Center(
                  child: Text(
                    'No orders yet',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
