import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class RateHelperScreen extends StatefulWidget {
  final String helperId;
  final String helperName;

  const RateHelperScreen({
    super.key,
    required this.helperId,
    required this.helperName,
  });

  @override
  State<RateHelperScreen> createState() => _RateHelperScreenState();
}

class _RateHelperScreenState extends State<RateHelperScreen> {
  String? _speedRating; // 'fast' or 'slow'
  String? _punctualityRating; // 'onTime' or 'late'
  bool _didNotShow = false;
  bool _didNotAnswer = false;
  bool _isLoading = false;

  Future<void> _submitRating() async {
    // Validation
    if (_didNotShow) {
      // If no-show, delete helper permanently
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Confirm No-Show'),
          content: const Text('Marking as "No Show" will PERMANENTLY DELETE this helper from the system. This cannot be undone. Continue?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('DELETE HELPER'),
            ),
          ],
        ),
      );

      if (confirm != true) return;

      setState(() => _isLoading = true);

      try {
        await FirebaseFirestore.instance.collection('helpers').doc(widget.helperId).delete();
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Helper permanently deleted due to no-show'), backgroundColor: Colors.red),
          );
          Navigator.pop(context);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
          );
        }
      } finally {
        setState(() => _isLoading = false);
      }
      return;
    }

    // Normal rating update
    if (_speedRating == null || _punctualityRating == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select speed and punctuality ratings'), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final docRef = FirebaseFirestore.instance.collection('helpers').doc(widget.helperId);
      
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final snapshot = await transaction.get(docRef);
        if (!snapshot.exists) {
          throw Exception('Helper not found');
        }

        final data = snapshot.data()!;
        final ratings = Map<String, dynamic>.from(data['ratings'] ?? {});

        // Increment ratings
        ratings[_speedRating!] = (ratings[_speedRating!] ?? 0) + 1;
        ratings[_punctualityRating!] = (ratings[_punctualityRating!] ?? 0) + 1;
        if (_didNotAnswer) {
          ratings['noAnswer'] = (ratings['noAnswer'] ?? 0) + 1;
        }

        transaction.update(docRef, {'ratings': ratings});
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Rating submitted successfully!'), backgroundColor: Colors.green),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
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
        title: const Text('Rate Helper'),
        backgroundColor: const Color(0xFF004E89),
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Rate: ${widget.helperName}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 30),

                    // Speed Rating
                    const Text('Speed', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _buildRatingButton('Fast', 'fast', _speedRating == 'fast', const Color(0xFF06D6A0), () {
                            setState(() => _speedRating = 'fast');
                          }),
                        ),
                        const SizedBox(width: 15),
                        Expanded(
                          child: _buildRatingButton('Slow', 'slow', _speedRating == 'slow', const Color(0xFFEF476F), () {
                            setState(() => _speedRating = 'slow');
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 30),

                    // Punctuality Rating
                    const Text('Punctuality', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _buildRatingButton('On Time', 'onTime', _punctualityRating == 'onTime', const Color(0xFF06D6A0), () {
                            setState(() => _punctualityRating = 'onTime');
                          }),
                        ),
                        const SizedBox(width: 15),
                        Expanded(
                          child: _buildRatingButton('Late', 'late', _punctualityRating == 'late', const Color(0xFFEF476F), () {
                            setState(() => _punctualityRating = 'late');
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 30),

                    // Issues
                    const Text('Issues', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Column(
                        children: [
                          CheckboxListTile(
                            title: const Text('Did Not Answer Phone'),
                            value: _didNotAnswer,
                            onChanged: (value) => setState(() => _didNotAnswer = value ?? false),
                          ),
                          const Divider(height: 1),
                          CheckboxListTile(
                            title: const Text('Did Not Show Up', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                            subtitle: const Text('⚠️ Will PERMANENTLY DELETE helper', style: TextStyle(fontSize: 12)),
                            value: _didNotShow,
                            onChanged: (value) => setState(() => _didNotShow = value ?? false),
                            activeColor: Colors.red,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Submit Button
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, -2))],
              ),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _submitRating,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6B35),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('Submit Rating', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRatingButton(String label, String value, bool isSelected, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isSelected ? color : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? color : Colors.grey.shade300, width: 2),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: isSelected ? Colors.white : Colors.grey.shade700,
            ),
          ),
        ),
      ),
    );
  }
}