import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class CompanyDashboard extends StatefulWidget {
  final String companyName;
  final String contactName;

  const CompanyDashboard({
    super.key,
    required this.companyName,
    required this.contactName,
  });

  @override
  State<CompanyDashboard> createState() => _CompanyDashboardState();
}

class _CompanyDashboardState extends State<CompanyDashboard> {
  int totalTrips = 0;
  double totalRevenue = 0.0;
  int activeHelpers = 0;
  int activeDrivers = 0;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    try {
      // Get total trips
      final tripsSnapshot = await FirebaseFirestore.instance
          .collection('closed_trips')
          .get();

      // Get helpers count
      final helpersSnapshot = await FirebaseFirestore.instance
          .collection('helpers')
          .get();

      // Get drivers count
      final driversSnapshot = await FirebaseFirestore.instance
          .collection('drivers')
          .get();

      // Calculate total revenue
      double revenue = 0.0;
      for (var trip in tripsSnapshot.docs) {
        final data = trip.data();
        revenue += (data['totalDriverPayment'] ?? 0.0).toDouble();
      }

      setState(() {
        totalTrips = tripsSnapshot.docs.length;
        totalRevenue = revenue;
        activeHelpers = helpersSnapshot.docs.length;
        activeDrivers = driversSnapshot.docs.length;
        isLoading = false;
      });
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
        title: const Text('Company Dashboard'),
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
                    const Text(
                      'Company Overview',
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.companyName,
                      style: const TextStyle(fontSize: 16, color: Colors.grey),
                    ),
                    const SizedBox(height: 30),

                    // Stats Grid
                    Row(
                      children: [
                        Expanded(
                          child: _buildStatCard(
                            '$activeHelpers',
                            'Active Helpers',
                            const Color(0xFF06D6A0),
                          ),
                        ),
                        const SizedBox(width: 15),
                        Expanded(
                          child: _buildStatCard(
                            '$activeDrivers',
                            'Active Drivers',
                            const Color(0xFFFF6B35),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 15),
                    Row(
                      children: [
                        Expanded(
                          child: _buildStatCard(
                            '$totalTrips',
                            'Total Trips',
                            const Color(0xFFFFD23F),
                          ),
                        ),
                        const SizedBox(width: 15),
                        Expanded(
                          child: _buildStatCard(
                            '\$${totalRevenue.toStringAsFixed(0)}',
                            'Total Revenue',
                            const Color(0xFF004E89),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 30),

                    // Recent Closed Trips
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Recent Trips',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        TextButton(
                          onPressed: () {
                            // Navigate to full trips list
                          },
                          child: const Text('View All'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 15),

                    // Real-time trips list
                    StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('closed_trips')
                          .orderBy('closedAt', descending: true)
                          .limit(10)
                          .snapshots(),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData) {
                          return const Center(child: CircularProgressIndicator());
                        }

                        if (snapshot.data!.docs.isEmpty) {
                          return Container(
                            padding: const EdgeInsets.all(40),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.inbox_outlined,
                                  size: 64,
                                  color: Colors.grey[300],
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'No trips yet',
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        return Column(
                          children: snapshot.data!.docs.map((doc) {
                            final trip = doc.data() as Map<String, dynamic>;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 15),
                              child: _buildTripCard(trip, doc.id),
                            );
                          }).toList(),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildStatCard(String value, String label, Color color) {
    return Container(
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
        children: [
          Text(
            value,
            style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: color),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: const TextStyle(fontSize: 14, color: Colors.grey),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildTripCard(Map<String, dynamic> trip, String tripId) {
    final driverName = trip['driverName'] ?? 'Unknown Driver';
    final totalJobs = trip['totalJobs'] ?? 0;
    final totalMiles = trip['totalMiles'] ?? 0;
    final totalPayment = (trip['totalDriverPayment'] ?? 0.0).toDouble();
    final closedAt = trip['closedAt'] as Timestamp?;
    
    String dateStr = 'Unknown date';
    if (closedAt != null) {
      final date = closedAt.toDate();
      dateStr = DateFormat('MMM dd, yyyy').format(date);
    }

    return InkWell(
      onTap: () {
        _showTripDetails(trip, tripId);
      },
      child: Container(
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
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Trip #${tripId.substring(0, 8)}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF06D6A0).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Completed',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF06D6A0),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '$driverName • $totalJobs jobs • ${totalMiles.toStringAsFixed(0)} miles',
              style: const TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 4),
            Text(
              dateStr,
              style: TextStyle(fontSize: 12, color: Colors.grey[400]),
            ),
            const SizedBox(height: 8),
            Text(
              'Driver Payment: \$${totalPayment.toStringAsFixed(2)}',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF004E89),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showTripDetails(Map<String, dynamic> trip, String tripId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) => SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Trip #${tripId.substring(0, 8)}',
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 24),
              _buildDetailRow('Driver', trip['driverName'] ?? 'N/A'),
              _buildDetailRow('Total Jobs', '${trip['totalJobs'] ?? 0}'),
              _buildDetailRow('Total Miles', '${trip['totalMiles'] ?? 0}'),
              _buildDetailRow('Total Cubic Feet', '${trip['totalCubicFeet'] ?? 0}'),
              _buildDetailRow('Cash Collected', '\$${(trip['totalCash'] ?? 0.0)}'),
              _buildDetailRow('Total Expenses', '\$${(trip['totalExpenses'] ?? 0.0)}'),
              const Divider(height: 32),
              _buildDetailRow(
                'Driver Payment',
                '\$${(trip['totalDriverPayment'] ?? 0.0).toStringAsFixed(2)}',
                isHighlighted: true,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {bool isHighlighted = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: isHighlighted ? 16 : 14,
              color: isHighlighted ? Colors.black : Colors.grey,
              fontWeight: isHighlighted ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: isHighlighted ? 18 : 14,
              fontWeight: FontWeight.bold,
              color: isHighlighted ? const Color(0xFF004E89) : Colors.black,
            ),
          ),
        ],
      ),
    );
  }
}
