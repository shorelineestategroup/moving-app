import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class HelperDashboard extends StatefulWidget {
  final String helperName;
  final String phone;
  final String city;
  final String zipCode;
  final bool isProfessionalStacker;

  const HelperDashboard({
    super.key,
    required this.helperName,
    required this.phone,
    required this.city,
    required this.zipCode,
    required this.isProfessionalStacker,
  });

  @override
  State<HelperDashboard> createState() => _HelperDashboardState();
}

class _HelperDashboardState extends State<HelperDashboard> {
  Map<String, dynamic> ratings = {
    'fast': 0,
    'slow': 0,
    'onTime': 0,
    'late': 0,
    'noShow': 0,
    'noAnswer': 0,
  };
  int totalJobs = 0;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadHelperData();
  }

  Future<void> _loadHelperData() async {
    try {
      // Find helper by phone number
      final querySnapshot = await FirebaseFirestore.instance
          .collection('helpers')
          .where('phone', isEqualTo: widget.phone)
          .limit(1)
          .get();

      if (querySnapshot.docs.isNotEmpty) {
        final helperData = querySnapshot.docs.first.data();
        
        if (helperData['ratings'] != null) {
          setState(() {
            ratings = Map<String, dynamic>.from(helperData['ratings']);
          });
        }

        // Count jobs from closed_trips
        final tripsSnapshot = await FirebaseFirestore.instance
            .collection('closed_trips')
            .where('helperPhone', isEqualTo: widget.phone)
            .get();

        setState(() {
          totalJobs = tripsSnapshot.docs.length;
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      setState(() => isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading data: $e')),
        );
      }
    }
  }

  void _signOut() {
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text('Helper Dashboard'),
        backgroundColor: const Color(0xFF004E89),
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _signOut,
            tooltip: 'Sign Out',
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Welcome, ${widget.helperName}!',
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Total Jobs Completed: $totalJobs',
                      style: const TextStyle(fontSize: 16, color: Colors.grey),
                    ),
                    const SizedBox(height: 30),

                    // Stats Card
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF06D6A0), Color(0xFF04B97F)],
                        ),
                        borderRadius: BorderRadius.circular(15),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          )
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildStatItem(Icons.work, '$totalJobs', 'Jobs'),
                          Container(width: 1, height: 40, color: Colors.white.withOpacity(0.3)),
                          _buildStatItem(
                            Icons.star,
                            '${((ratings['fast'] ?? 0) + (ratings['onTime'] ?? 0))}',
                            'Positive',
                          ),
                          Container(width: 1, height: 40, color: Colors.white.withOpacity(0.3)),
                          _buildStatItem(
                            Icons.warning,
                            '${((ratings['slow'] ?? 0) + (ratings['late'] ?? 0))}',
                            'Negative',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Ratings Breakdown
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(15),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          )
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Performance Ratings',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 20),
                          _buildRatingBar('Fast', ratings['fast'] ?? 0, Colors.green),
                          _buildRatingBar('Slow', ratings['slow'] ?? 0, Colors.orange),
                          _buildRatingBar('On Time', ratings['onTime'] ?? 0, Colors.blue),
                          _buildRatingBar('Late', ratings['late'] ?? 0, Colors.red),
                          _buildRatingBar('No Show', ratings['noShow'] ?? 0, Colors.purple),
                          _buildRatingBar('No Answer', ratings['noAnswer'] ?? 0, Colors.grey),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Available for Work Card
                    Container(
                      padding: const EdgeInsets.all(30),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(15),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          )
                        ],
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 80,
                            height: 80,
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                              ),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.phone, size: 40, color: Colors.white),
                          ),
                          const SizedBox(height: 20),
                          const Text(
                            'Available for Work',
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Drivers can see your profile and call you for jobs',
                            style: TextStyle(color: Colors.grey),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Info Card
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(15),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          )
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Your Information',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 15),
                          _buildInfoRow('Name', widget.helperName),
                          _buildInfoRow('Phone', widget.phone),
                          _buildInfoRow('City', widget.city),
                          _buildInfoRow('Zip Code', widget.zipCode),
                          _buildInfoRow(
                            'Professional Stacker',
                            widget.isProfessionalStacker ? '✅ Yes' : '❌ No',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildStatItem(IconData icon, String value, String label) {
    return Column(
      children: [
        Icon(icon, color: Colors.white, size: 30),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.8),
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildRatingBar(String label, int count, Color color) {
    final total = ratings.values.fold<int>(0, (sum, val) => sum + (val as int));
    final percentage = total > 0 ? (count / total) : 0.0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
              Text('$count', style: TextStyle(color: color, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: percentage,
              backgroundColor: Colors.grey[200],
              valueColor: AlwaysStoppedAnimation<Color>(color),
              minHeight: 8,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
