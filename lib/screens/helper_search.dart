import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'rate_helper.dart';

class HelperSearchScreen extends StatefulWidget {
  const HelperSearchScreen({super.key});

  @override
  State<HelperSearchScreen> createState() => _HelperSearchScreenState();
}

class _HelperSearchScreenState extends State<HelperSearchScreen> {
  final _cityController = TextEditingController();
  final _zipController = TextEditingController();
  List<Map<String, dynamic>> _helpers = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadAllHelpers();
  }

  Future<void> _loadAllHelpers() async {
    setState(() => _isLoading = true);
    try {
      final snapshot = await FirebaseFirestore.instance.collection('helpers').get();
      setState(() {
        _helpers = snapshot.docs.map((doc) {
          final data = doc.data();
          data['id'] = doc.id;
          return data;
        }).toList();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading helpers: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _searchHelpers() async {
    final city = _cityController.text.trim().toLowerCase();
    final zip = _zipController.text.trim();

    if (city.isEmpty && zip.isEmpty) {
      _loadAllHelpers();
      return;
    }

    setState(() => _isLoading = true);
    try {
      Query query = FirebaseFirestore.instance.collection('helpers');

      final snapshot = await query.get();
      
      setState(() {
        _helpers = snapshot.docs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final helperCity = (data['city'] ?? '').toString().toLowerCase();
          final helperZip = (data['zipCode'] ?? '').toString();

          if (city.isNotEmpty && zip.isNotEmpty) {
            return helperCity.contains(city) && helperZip == zip;
          } else if (city.isNotEmpty) {
            return helperCity.contains(city);
          } else {
            return helperZip == zip;
          }
        }).map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          data['id'] = doc.id;
          return data;
        }).toList();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error searching: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text('Search Helpers'),
        backgroundColor: const Color(0xFF004E89),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // Search Filters
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                TextField(
                  controller: _cityController,
                  decoration: InputDecoration(
                    labelText: 'Search by City',
                    prefixIcon: const Icon(Icons.location_city),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    filled: true,
                    fillColor: const Color(0xFFF8F9FA),
                  ),
                  onChanged: (_) => _searchHelpers(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _zipController,
                  decoration: InputDecoration(
                    labelText: 'Search by Zip Code',
                    prefixIcon: const Icon(Icons.pin_drop),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    filled: true,
                    fillColor: const Color(0xFFF8F9FA),
                  ),
                  keyboardType: TextInputType.number,
                  onChanged: (_) => _searchHelpers(),
                ),
              ],
            ),
          ),

          // Results
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _helpers.isEmpty
                    ? const Center(child: Text('No helpers found', style: TextStyle(fontSize: 16, color: Colors.grey)))
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _helpers.length,
                        itemBuilder: (context, index) {
                          final helper = _helpers[index];
                          return _buildHelperCard(helper);
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildHelperCard(Map<String, dynamic> helper) {
    final ratings = helper['ratings'] as Map<String, dynamic>? ?? {};
    final isPro = helper['isProfessionalStacker'] ?? false;

    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  helper['name'] ?? 'Unknown',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              if (isPro)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF06D6A0),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text('PRO', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.location_on, size: 16, color: Colors.grey),
              const SizedBox(width: 4),
              Text('${helper['city'] ?? 'N/A'} • ${helper['zipCode'] ?? 'N/A'}', style: const TextStyle(color: Colors.grey)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.phone, size: 16, color: Colors.grey),
              const SizedBox(width: 4),
              Text(helper['phone'] ?? 'N/A', style: const TextStyle(color: Colors.grey)),
            ],
          ),
          const SizedBox(height: 12),

          // Compact Ratings Display
          _buildCompactRatings(ratings),
          const SizedBox(height: 12),

          // Rate Button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => RateHelperScreen(
                      helperId: helper['id'],
                      helperName: helper['name'] ?? 'Unknown',
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.star, color: Colors.white),
              label: const Text('Rate Helper', style: TextStyle(color: Colors.white)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF06D6A0),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactRatings(Map<String, dynamic> ratings) {
    final fast = ratings['fast'] ?? 0;
    final onTime = ratings['onTime'] ?? 0;
    final slow = ratings['slow'] ?? 0;
    final late = ratings['late'] ?? 0;
    final noAnswer = ratings['noAnswer'] ?? 0;

    final hasRatings = (fast + onTime + slow + late + noAnswer) > 0;

    if (!hasRatings) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.grey[100],
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Center(
          child: Text(
            '⭐ No ratings yet',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        children: [
          // Good ratings (top row)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildRatingItem('✅ Fast', fast, Colors.green),
              _buildRatingItem('⏰ On Time', onTime, Colors.blue),
            ],
          ),
          const SizedBox(height: 8),
          // Bad ratings (bottom row)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildRatingItem('❌ Slow', slow, Colors.orange),
              _buildRatingItem('⏱️ Late', late, Colors.red),
              _buildRatingItem('📵 No Answer', noAnswer, Colors.grey),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRatingItem(String label, int count, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey[600],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: count > 0 ? color : Colors.grey[300],
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _cityController.dispose();
    _zipController.dispose();
    super.dispose();
  }
}
