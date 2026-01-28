import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';

class CloseTripScreen extends StatefulWidget {
  final String driverName;
  final String driverPhone;

  const CloseTripScreen({
    super.key,
    required this.driverName,
    required this.driverPhone,
  });

  @override
  State<CloseTripScreen> createState() => _CloseTripScreenState();
}

class _CloseTripScreenState extends State<CloseTripScreen> {
  final _formKey = GlobalKey<FormState>();
  final PageController _pageController = PageController();
  
  // Trip-level fields
  final _totalMilesController = TextEditingController();
  final _payRateMileController = TextEditingController(text: '0.65');
  final _payRateCubicController = TextEditingController(text: '0.65');
  final _numberOfJobsController = TextEditingController(text: '1');
  
  // Jobs list
  List<Map<String, dynamic>> _jobs = [];
  
  // Trip-level expenses
  final List<Map<String, dynamic>> _tolls = [];
  final List<Map<String, dynamic>> _repairs = [];
  final List<Map<String, dynamic>> _otherExpenses = [];
  
  bool _isLoading = false;
  double _calculatedPay = 0.0;
  int _currentStep = 0; // 0=Trip Info, 1=Jobs, 2=Expenses, 3=Review

  @override
  void initState() {
    super.initState();
    _initializeJobs();
  }

  void _initializeJobs() {
    setState(() {
      _jobs = [_createNewJob()];
    });
  }

  Map<String, dynamic> _createNewJob() {
    return {
      'jobNumber': _jobs.length + 1,
      'cubicFeet': '',
      'paymentMethod': 'Cash',
      'paidTo': 'Driver',
      'amount': '',
      'extraServices': [],
      'billOfLading': null,
      'inventory': null,
      'billOfLadingUrl': '',
      'inventoryUrl': '',
    };
  }

  void _updateNumberOfJobs() {
    final newCount = int.tryParse(_numberOfJobsController.text) ?? 1;
    if (newCount < 1) {
      _numberOfJobsController.text = '1';
      return;
    }
    
    setState(() {
      if (newCount > _jobs.length) {
        while (_jobs.length < newCount) {
          _jobs.add(_createNewJob());
        }
      } else if (newCount < _jobs.length) {
        _jobs = _jobs.sublist(0, newCount);
      }
    });
    _calculatePay();
  }

  Future<void> _pickDocument(int jobIndex, String docType) async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.camera);
    
    if (image != null) {
      setState(() {
        if (docType == 'billOfLading') {
          _jobs[jobIndex]['billOfLading'] = File(image.path);
        } else if (docType == 'inventory') {
          _jobs[jobIndex]['inventory'] = File(image.path);
        }
      });
    }
  }

  Future<String> _uploadDocument(File file, String tripId, int jobNumber, String docType) async {
    try {
      final ref = FirebaseStorage.instance
          .ref()
          .child('trip_documents/$tripId/job_$jobNumber/$docType/${DateTime.now().millisecondsSinceEpoch}.jpg');
      
      await ref.putFile(file);
      return await ref.getDownloadURL();
    } catch (e) {
      throw Exception('Upload failed: $e');
    }
  }

  void _calculatePay() {
    final miles = double.tryParse(_totalMilesController.text) ?? 0;
    final rateMile = double.tryParse(_payRateMileController.text) ?? 0.65;
    final rateCubic = double.tryParse(_payRateCubicController.text) ?? 0.65;
    
    double totalCubicFeet = 0;
    for (var job in _jobs) {
      totalCubicFeet += double.tryParse(job['cubicFeet']?.toString() ?? '0') ?? 0;
    }
    
    double basePay = (miles * rateMile) + (totalCubicFeet * rateCubic);
    
    double cashCollected = 0;
    for (var job in _jobs) {
      if (job['paidTo'] == 'Driver') {
        cashCollected += double.tryParse(job['amount']?.toString() ?? '0') ?? 0;
      }
    }
    
    double totalExpenses = 0;
    for (var toll in _tolls) {
      totalExpenses += double.tryParse(toll['amount']?.toString() ?? '0') ?? 0;
    }
    for (var repair in _repairs) {
      totalExpenses += double.tryParse(repair['amount']?.toString() ?? '0') ?? 0;
    }
    for (var expense in _otherExpenses) {
      totalExpenses += double.tryParse(expense['amount']?.toString() ?? '0') ?? 0;
    }
    
    double extraServicesPaid = 0;
    for (var job in _jobs) {
      for (var service in (job['extraServices'] ?? [])) {
        if (service['paidTo'] == 'Driver') {
          extraServicesPaid += double.tryParse(service['amount']?.toString() ?? '0') ?? 0;
        }
      }
    }
    
    setState(() {
      _calculatedPay = basePay - cashCollected + totalExpenses + extraServicesPaid;
    });
  }

  void _nextStep() {
    if (_currentStep < 3) {
      setState(() => _currentStep++);
      _pageController.animateToPage(
        _currentStep,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _previousStep() {
    if (_currentStep > 0) {
      setState(() => _currentStep--);
      _pageController.animateToPage(
        _currentStep,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  Future<void> _submitTrip() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Submit Trip?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Total Payment: \$${_calculatedPay.toStringAsFixed(2)}'),
            Text('Number of Jobs: ${_jobs.length}'),
            const SizedBox(height: 8),
            const Text('Are you sure you want to submit this trip?'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCEL'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF06D6A0)),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('SUBMIT'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please complete all required fields'), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final tripRef = await FirebaseFirestore.instance.collection('closed_trips').add({
        'driverName': widget.driverName,
        'driverPhone': widget.driverPhone,
        'totalMiles': double.tryParse(_totalMilesController.text) ?? 0,
        'payRateMile': double.tryParse(_payRateMileController.text) ?? 0.65,
        'payRateCubic': double.tryParse(_payRateCubicController.text) ?? 0.65,
        'numberOfJobs': _jobs.length,
        'totalDriverPayment': _calculatedPay,
        'totalCash': _jobs.where((j) => j['paidTo'] == 'Driver')
            .fold(0.0, (sum, j) => sum + (double.tryParse(j['amount']?.toString() ?? '0') ?? 0)),
        'totalCubicFeet': _jobs.fold(0.0, (sum, j) => sum + (double.tryParse(j['cubicFeet']?.toString() ?? '0') ?? 0)),
        'totalExpenses': _tolls.fold(0.0, (sum, t) => sum + (double.tryParse(t['amount']?.toString() ?? '0') ?? 0)) +
            _repairs.fold(0.0, (sum, r) => sum + (double.tryParse(r['amount']?.toString() ?? '0') ?? 0)) +
            _otherExpenses.fold(0.0, (sum, e) => sum + (double.tryParse(e['amount']?.toString() ?? '0') ?? 0)),
        'closedAt': FieldValue.serverTimestamp(),
        'status': 'pending',
      });

      final tripId = tripRef.id;

      List<Map<String, dynamic>> jobsData = [];
      for (int i = 0; i < _jobs.length; i++) {
        final job = Map<String, dynamic>.from(_jobs[i]);
        
        if (job['billOfLading'] != null) {
          job['billOfLadingUrl'] = await _uploadDocument(
            job['billOfLading'],
            tripId,
            job['jobNumber'],
            'bill_of_lading',
          );
        }
        
        if (job['inventory'] != null) {
          job['inventoryUrl'] = await _uploadDocument(
            job['inventory'],
            tripId,
            job['jobNumber'],
            'inventory',
          );
        }
        
        job.remove('billOfLading');
        job.remove('inventory');
        
        jobsData.add(job);
      }

      await tripRef.update({
        'jobs': jobsData,
        'tolls': _tolls,
        'repairs': _repairs,
        'otherExpenses': _otherExpenses,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Trip closed successfully!'), backgroundColor: Colors.green),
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
  Widget _buildProgressIndicator() {
    final steps = ['Trip Info', 'Jobs', 'Expenses', 'Review'];
    
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
      child: Row(
        children: List.generate(steps.length, (index) {
          final isActive = index == _currentStep;
          final isCompleted = index < _currentStep;
          
          return Expanded(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isCompleted
                              ? const Color(0xFF06D6A0)
                              : isActive
                                  ? const Color(0xFF118AB2)
                                  : Colors.grey.shade300,
                        ),
                        child: Center(
                          child: isCompleted
                              ? const Icon(Icons.check, color: Colors.white, size: 20)
                              : Text(
                                  '${index + 1}',
                                  style: TextStyle(
                                    color: isActive ? Colors.white : Colors.grey.shade600,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        steps[index],
                        style: TextStyle(
                          fontSize: 11,
                          color: isActive ? const Color(0xFF118AB2) : Colors.grey.shade600,
                          fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                ),
                if (index < steps.length - 1)
                  Container(
                    height: 2,
                    width: 20,
                    color: isCompleted ? const Color(0xFF06D6A0) : Colors.grey.shade300,
                  ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _buildTripInfoPage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader('Trip Information'),
            _buildCard([
              _buildTextField(
                'Total Miles',
                _totalMilesController,
                keyboardType: TextInputType.number,
                onChanged: (_) => _calculatePay(),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _buildTextField(
                      'Pay Rate (Mile)',
                      _payRateMileController,
                      prefix: '\$',
                      keyboardType: TextInputType.number,
                      onChanged: (_) => _calculatePay(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildTextField(
                      'Pay Rate (Cubic Ft)',
                      _payRateCubicController,
                      prefix: '\$',
                      keyboardType: TextInputType.number,
                      onChanged: (_) => _calculatePay(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildTextField(
                'Number of Jobs',
                _numberOfJobsController,
                keyboardType: TextInputType.number,
                onChanged: (_) => _updateNumberOfJobs(),
              ),
            ]),
          ],
        ),
      ),
    );
  }
  Widget _buildJobsPage() {
    return Column(
      children: [
        Container(
          color: Colors.white,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: List.generate(_jobs.length, (index) {
                final job = _jobs[index];
                final hasData = (job['cubicFeet']?.toString() ?? '').isNotEmpty;
                
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Job ${index + 1}'),
                        if (hasData)
                          const Padding(
                            padding: EdgeInsets.only(left: 4),
                            child: Icon(Icons.check_circle, size: 14, color: Color(0xFF06D6A0)),
                          ),
                      ],
                    ),
                    selected: false,
                    onSelected: (_) {},
                    backgroundColor: Colors.grey.shade200,
                  ),
                );
              }),
            ),
          ),
        ),
        
        Expanded(
          child: PageView.builder(
            itemCount: _jobs.length,
            itemBuilder: (context, jobIndex) => _buildJobForm(jobIndex),
          ),
        ),
      ],
    );
  }

  Widget _buildJobForm(int jobIndex) {
    final job = _jobs[jobIndex];
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader('Job ${jobIndex + 1} Details'),
          
          _buildCard([
            TextFormField(
              initialValue: job['cubicFeet']?.toString() ?? '',
              decoration: const InputDecoration(
                labelText: 'Cubic Feet',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              onChanged: (value) {
                job['cubicFeet'] = value;
                _calculatePay();
              },
              validator: (value) => value == null || value.isEmpty ? 'Required' : null,
            ),
            const SizedBox(height: 16),
            
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: job['paymentMethod'],
                    decoration: const InputDecoration(
                      labelText: 'Payment Method',
                      border: OutlineInputBorder(),
                    ),
                    items: ['Cash', 'Check', 'Credit Card', 'Other']
                        .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                        .toList(),
                    onChanged: (value) {
                      setState(() {
                        job['paymentMethod'] = value;
                      });
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: job['paidTo'],
                    decoration: const InputDecoration(
                      labelText: 'Paid To',
                      border: OutlineInputBorder(),
                    ),
                    items: ['Driver', 'Company']
                        .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                        .toList(),
                    onChanged: (value) {
                      setState(() {
                        job['paidTo'] = value;
                        _calculatePay();
                      });
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            TextFormField(
              initialValue: job['amount']?.toString() ?? '',
              decoration: const InputDecoration(
                labelText: 'Amount',
                prefixText: '\$',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              onChanged: (value) {
                job['amount'] = value;
                _calculatePay();
              },
              validator: (value) => value == null || value.isEmpty ? 'Required' : null,
            ),
          ]),
          
          const SizedBox(height: 20),
          
          _buildSectionHeader('Documents'),
          _buildCard([
            _buildDocumentUploadButton(
              'Bill of Lading',
              job['billOfLading'] != null,
              () => _pickDocument(jobIndex, 'billOfLading'),
            ),
            const SizedBox(height: 12),
            _buildDocumentUploadButton(
              'Inventory',
              job['inventory'] != null,
              () => _pickDocument(jobIndex, 'inventory'),
            ),
          ]),
          
          const SizedBox(height: 20),
          
          _buildSectionHeader('Extra Services'),
          _buildCard([
            ...List.generate(job['extraServices'].length, (i) => 
              _buildExtraServiceRow(job['extraServices'], i)),
            ElevatedButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Add Extra Service'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF06D6A0),
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                setState(() {
                  job['extraServices'].add({
                    'name': '',
                    'amount': '',
                    'paidTo': 'Driver',
                  });
                });
              },
            ),
          ]),
        ],
      ),
    );
  }

  Widget _buildDocumentUploadButton(String label, bool hasDocument, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(color: hasDocument ? const Color(0xFF06D6A0) : Colors.grey.shade300),
          borderRadius: BorderRadius.circular(8),
          color: hasDocument ? const Color(0xFF06D6A0).withOpacity(0.1) : Colors.white,
        ),
        child: Row(
          children: [
            Icon(
              hasDocument ? Icons.check_circle : Icons.camera_alt,
              color: hasDocument ? const Color(0xFF06D6A0) : Colors.grey,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  color: hasDocument ? const Color(0xFF06D6A0) : Colors.black87,
                ),
              ),
            ),
            if (hasDocument)
              const Text(
                'Uploaded',
                style: TextStyle(color: Color(0xFF06D6A0), fontSize: 12),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildExtraServiceRow(List<Map<String, dynamic>> services, int index) {
    final service = services[index];
    
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                flex: 2,
                child: TextFormField(
                  initialValue: service['name']?.toString() ?? '',
                  decoration: const InputDecoration(
                    labelText: 'Service Name',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  ),
                  onChanged: (value) => service['name'] = value,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  initialValue: service['amount']?.toString() ?? '',
                  decoration: const InputDecoration(
                    labelText: 'Amount',
                    prefixText: '\$',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  ),
                  keyboardType: TextInputType.number,
                  onChanged: (value) {
                    service['amount'] = value;
                    _calculatePay();
                  },
                ),
              ),
              IconButton(
                icon: const Icon(Icons.delete, color: Colors.red),
                onPressed: () {
                  setState(() {
                    services.removeAt(index);
                    _calculatePay();
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: RadioListTile<String>(
                  title: const Text('Company', style: TextStyle(fontSize: 13)),
                  value: 'Company',
                  groupValue: service['paidTo'],
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  onChanged: (value) {
                    setState(() {
                      service['paidTo'] = value;
                      _calculatePay();
                    });
                  },
                ),
              ),
              Expanded(
                child: RadioListTile<String>(
                  title: const Text('Driver', style: TextStyle(fontSize: 13)),
                  value: 'Driver',
                  groupValue: service['paidTo'],
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  onChanged: (value) {
                    setState(() {
                      service['paidTo'] = value;
                      _calculatePay();
                    });
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
  Widget _buildExpensesPage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader('Trip Expenses'),
          
          _buildCard([
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Tolls', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                IconButton(
                  icon: const Icon(Icons.add_circle, color: Color(0xFF06D6A0)),
                  onPressed: () {
                    setState(() {
                      _tolls.add({'amount': '', 'details': ''});
                    });
                  },
                ),
              ],
            ),
            ...List.generate(_tolls.length, (i) => _buildExpenseRow(_tolls, i)),
          ]),
          
          const SizedBox(height: 16),
          
          _buildCard([
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Repairs', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                IconButton(
                  icon: const Icon(Icons.add_circle, color: Color(0xFF06D6A0)),
                  onPressed: () {
                    setState(() {
                      _repairs.add({'amount': '', 'details': ''});
                    });
                  },
                ),
              ],
            ),
            ...List.generate(_repairs.length, (i) => _buildExpenseRow(_repairs, i)),
          ]),
          
          const SizedBox(height: 16),
          
          _buildCard([
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Other Expenses', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                IconButton(
                  icon: const Icon(Icons.add_circle, color: Color(0xFF06D6A0)),
                  onPressed: () {
                    setState(() {
                      _otherExpenses.add({'amount': '', 'details': ''});
                    });
                  },
                ),
              ],
            ),
            ...List.generate(_otherExpenses.length, (i) => _buildExpenseRow(_otherExpenses, i)),
          ]),
        ],
      ),
    );
  }

  Widget _buildExpenseRow(List<Map<String, dynamic>> list, int index) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            flex: 1,
            child: TextFormField(
              initialValue: list[index]['amount']?.toString() ?? '',
              decoration: const InputDecoration(
                labelText: 'Amount',
                prefixText: '\$',
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              ),
              keyboardType: TextInputType.number,
              onChanged: (value) {
                list[index]['amount'] = value;
                _calculatePay();
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TextFormField(
              initialValue: list[index]['details']?.toString() ?? '',
              decoration: const InputDecoration(
                labelText: 'Details',
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              ),
              onChanged: (value) {
                list[index]['details'] = value;
              },
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete, color: Colors.red),
            onPressed: () {
              setState(() {
                list.removeAt(index);
                _calculatePay();
              });
            },
          ),
        ],
      ),
    );
  }
  Widget _buildReviewPage() {
    final miles = double.tryParse(_totalMilesController.text) ?? 0;
    final rateMile = double.tryParse(_payRateMileController.text) ?? 0.65;
    final rateCubic = double.tryParse(_payRateCubicController.text) ?? 0.65;
    final totalCubicFeet = _jobs.fold(0.0, (sum, j) => sum + (double.tryParse(j['cubicFeet']?.toString() ?? '0') ?? 0));
    final totalCash = _jobs.where((j) => j['paidTo'] == 'Driver')
        .fold(0.0, (sum, j) => sum + (double.tryParse(j['amount']?.toString() ?? '0') ?? 0));
    final totalExpenses = _tolls.fold(0.0, (sum, t) => sum + (double.tryParse(t['amount']?.toString() ?? '0') ?? 0)) +
        _repairs.fold(0.0, (sum, r) => sum + (double.tryParse(r['amount']?.toString() ?? '0') ?? 0)) +
        _otherExpenses.fold(0.0, (sum, e) => sum + (double.tryParse(e['amount']?.toString() ?? '0') ?? 0));
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader('Review & Submit'),
          
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF06D6A0), Color(0xFF04B97F)],
              ),
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF06D6A0).withOpacity(0.3),
                  blurRadius: 15,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              children: [
                const Text(
                  'Total Driver Payment',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '\$${_calculatedPay.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 42,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 20),
                const Divider(color: Colors.white70),
                const SizedBox(height: 12),
                _buildSummaryRow('Miles Pay', '\$${(miles * rateMile).toStringAsFixed(2)}'),
                _buildSummaryRow('Cubic Feet Pay', '\$${(totalCubicFeet * rateCubic).toStringAsFixed(2)}'),
                _buildSummaryRow('Cash Collected', '-\$${totalCash.toStringAsFixed(2)}'),
                _buildSummaryRow('Expenses', '+\$${totalExpenses.toStringAsFixed(2)}'),
              ],
            ),
          ),
          
          const SizedBox(height: 24),
          
          _buildCard([
            _buildInfoRow('Driver', widget.driverName),
            _buildInfoRow('Phone', widget.driverPhone),
            _buildInfoRow('Total Miles', miles.toStringAsFixed(1)),
            _buildInfoRow('Number of Jobs', '${_jobs.length}'),
            _buildInfoRow('Total Cubic Feet', totalCubicFeet.toStringAsFixed(1)),
          ]),
          
          const SizedBox(height: 24),
          
          _buildSectionHeader('Jobs Summary'),
          ...List.generate(_jobs.length, (i) {
            final job = _jobs[i];
            return _buildCard([
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Job ${i + 1}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text('${job['cubicFeet'] ?? 0} cu ft'),
                ],
              ),
              const SizedBox(height: 8),
              _buildInfoRow('Payment', '${job['paymentMethod']} - \$${job['amount'] ?? 0}'),
              _buildInfoRow('Paid To', job['paidTo'] ?? 'N/A'),
              if (job['extraServices'].isNotEmpty)
                _buildInfoRow('Extra Services', '${job['extraServices'].length}'),
            ]);
          }),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 14)),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey.shade600)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
  Widget _buildNavigationButtons() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          if (_currentStep > 0)
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  side: const BorderSide(color: Color(0xFF118AB2)),
                ),
                onPressed: _previousStep,
                child: const Text('PREVIOUS', style: TextStyle(color: Color(0xFF118AB2))),
              ),
            ),
          if (_currentStep > 0) const SizedBox(width: 16),
          Expanded(
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _currentStep == 3 ? const Color(0xFF06D6A0) : const Color(0xFF118AB2),
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              onPressed: _isLoading
                  ? null
                  : _currentStep == 3
                      ? _submitTrip
                      : _nextStep,
              child: _isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : Text(
                      _currentStep == 3 ? 'SUBMIT TRIP' : 'NEXT',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: Color(0xFF004E89),
        ),
      ),
    );
  }

  Widget _buildCard(List<Widget> children) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _buildTextField(
    String label,
    TextEditingController controller, {
    String? prefix,
    TextInputType? keyboardType,
    Function(String)? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        prefixText: prefix,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
      keyboardType: keyboardType,
      onChanged: onChanged,
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Required';
        }
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text('Close Trip'),
        backgroundColor: const Color(0xFF004E89),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          _buildProgressIndicator(),
          Expanded(
            child: PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              onPageChanged: (index) => setState(() => _currentStep = index),
              children: [
                _buildTripInfoPage(),
                _buildJobsPage(),
                _buildExpensesPage(),
                _buildReviewPage(),
              ],
            ),
          ),
          _buildNavigationButtons(),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _totalMilesController.dispose();
    _payRateMileController.dispose();
    _payRateCubicController.dispose();
    _numberOfJobsController.dispose();
    _pageController.dispose();
    super.dispose();
  }
}
