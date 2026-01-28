import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:math';

class LicensePaymentScreen extends StatefulWidget {
  final String userId;
  final String userType; // 'driver' or 'company'
  final VoidCallback onPaymentComplete;

  const LicensePaymentScreen({
    super.key,
    required this.userId,
    required this.userType,
    required this.onPaymentComplete,
  });

  @override
  State<LicensePaymentScreen> createState() => _LicensePaymentScreenState();
}

class _LicensePaymentScreenState extends State<LicensePaymentScreen> {
  String selectedPlan = 'annual'; // 'monthly' or 'annual'
  bool isProcessing = false;

  // Check if user needs to pay (after Jan 1, 2027)
  bool get requiresPayment {
    final now = DateTime.now();
    final licenseStartDate = DateTime(2027, 1, 1);
    return now.isAfter(licenseStartDate);
  }

  // Check if within grace period (7 days after Jan 1, 2027)
  bool get isInGracePeriod {
    final now = DateTime.now();
    final licenseStartDate = DateTime(2027, 1, 1);
    final gracePeriodEnd = licenseStartDate.add(const Duration(days: 7));
    return now.isAfter(licenseStartDate) && now.isBefore(gracePeriodEnd);
  }

  String _generateLicenseKey() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random();
    final part1 = List.generate(4, (_) => chars[random.nextInt(chars.length)]).join();
    final part2 = List.generate(4, (_) => random.nextInt(10)).join();
    return 'MOVE-2027-$part1-$part2';
  }

  Future<void> _processPayment() async {
    setState(() => isProcessing = true);

    try {
      final licenseKey = _generateLicenseKey();
      final now = DateTime.now();
      final expiryDate = selectedPlan == 'annual'
          ? now.add(const Duration(days: 365))
          : now.add(const Duration(days: 30));

      // Save license to Firestore
      await FirebaseFirestore.instance.collection('licenses').add({
        'userId': widget.userId,
        'userType': widget.userType,
        'plan': selectedPlan,
        'licenseKey': licenseKey,
        'activatedDate': Timestamp.fromDate(now),
        'expiryDate': Timestamp.fromDate(expiryDate),
        'autoRenew': true,
        'amount': selectedPlan == 'annual' ? 59.99 : 9.99,
        'status': 'active',
      });

      if (mounted) {
        // Show success dialog
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            title: const Text('Payment Successful!'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Your license has been activated.'),
                const SizedBox(height: 16),
                const Text(
                  'License Key:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey[200],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    licenseKey,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Valid until: ${expiryDate.toString().split(' ')[0]}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  widget.onPaymentComplete();
                },
                child: const Text('Continue'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Payment error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('License Payment'),
        backgroundColor: const Color(0xFF667eea),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Grace Period Warning
              if (isInGracePeriod)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.orange[100],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.orange, width: 2),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.warning, color: Colors.orange, size: 30),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Grace Period Active',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'You have ${7 - DateTime.now().difference(DateTime(2027, 1, 1)).inDays} days remaining to activate your license.',
                              style: const TextStyle(fontSize: 14),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              if (isInGracePeriod) const SizedBox(height: 24),

              // Header
              const Text(
                'Choose Your Plan',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Starting January 1, 2027, drivers and companies require an active license.',
                style: TextStyle(color: Colors.grey, fontSize: 14),
              ),
              const SizedBox(height: 4),
              const Text(
                'Helpers are always FREE!',
                style: TextStyle(
                  color: Colors.green,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 32),

              // Annual Plan Card
              _buildPlanCard(
                title: 'Annual Plan',
                subtitle: 'Best Value - Save 50%',
                price: '\$59.99',
                period: '/year',
                features: [
                  'Full access to all features',
                  'Priority support',
                  'Automatic renewal',
                  'Save \$60 compared to monthly',
                ],
                isRecommended: true,
                planType: 'annual',
              ),
              const SizedBox(height: 16),

              // Monthly Plan Card
              _buildPlanCard(
                title: 'Monthly Plan',
                subtitle: 'Pay as you go',
                price: '\$9.99',
                period: '/month',
                features: [
                  'Full access to all features',
                  'Standard support',
                  'Automatic renewal',
                  'Cancel anytime',
                ],
                isRecommended: false,
                planType: 'monthly',
              ),
              const SizedBox(height: 32),

              // Payment Button
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: isProcessing ? null : _processPayment,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF667eea),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: isProcessing
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(
                          'Activate ${selectedPlan == 'annual' ? 'Annual' : 'Monthly'} Plan - ${selectedPlan == 'annual' ? '\$59.99' : '\$9.99'}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 16),

              // Terms
              const Text(
                '* Payment will be charged to your account. Auto-renewal can be disabled anytime from settings.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPlanCard({
    required String title,
    required String subtitle,
    required String price,
    required String period,
    required List<String> features,
    required bool isRecommended,
    required String planType,
  }) {
    final isSelected = selectedPlan == planType;

    return GestureDetector(
      onTap: () => setState(() => selectedPlan = planType),
      child: Container(
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF667eea).withOpacity(0.1) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? const Color(0xFF667eea) : Colors.grey[300]!,
            width: isSelected ? 3 : 1,
          ),
        ),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              subtitle,
                              style: TextStyle(
                                color: isRecommended ? Colors.green : Colors.grey,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Radio<String>(
                        value: planType,
                        groupValue: selectedPlan,
                        onChanged: (value) {
                          setState(() => selectedPlan = value!);
                        },
                        activeColor: const Color(0xFF667eea),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        price,
                        style: const TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF667eea),
                        ),
                      ),
                      Text(
                        period,
                        style: const TextStyle(
                          fontSize: 16,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ...features.map((feature) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.check_circle,
                              color: Colors.green,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                feature,
                                style: const TextStyle(fontSize: 14),
                              ),
                            ),
                          ],
                        ),
                      )),
                ],
              ),
            ),
            if (isRecommended)
              Positioned(
                top: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: const BoxDecoration(
                    color: Colors.green,
                    borderRadius: BorderRadius.only(
                      topRight: Radius.circular(16),
                      bottomLeft: Radius.circular(16),
                    ),
                  ),
                  child: const Text(
                    'RECOMMENDED',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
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
