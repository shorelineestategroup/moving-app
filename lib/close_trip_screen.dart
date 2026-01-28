import 'package:flutter/material.dart';
import 'trip_model.dart'; 

class CloseTripScreen extends StatefulWidget {
  final String driverName;
  final String driverPhone;

  const CloseTripScreen({
    super.key, 
    required this.driverName, 
    required this.driverPhone
  });

  @override
  State<CloseTripScreen> createState() => _CloseTripScreenState();
}

class _CloseTripScreenState extends State<CloseTripScreen> {
  int _currentStep = 0;
  TripSettlement trip = TripSettlement();
  int jobCount = 3;

  @override
  void initState() {
    super.initState();
    // Pre-initialize the job list
    trip.jobs = List.generate(jobCount, (index) => JobEntry());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Close Trip Settlement'),
        backgroundColor: const Color(0xFF06D6A0),
      ),
      body: Stepper(
        type: StepperType.vertical,
        currentStep: _currentStep,
        onStepContinue: () {
          if (_currentStep < 2) {
            setState(() => _currentStep += 1);
          }
        },
        onStepCancel: () {
          if (_currentStep > 0) setState(() => _currentStep -= 1);
        },
        steps: [
          // STEP 1: GENERAL TRIP INFO
          Step(
            isActive: _currentStep >= 0,
            title: const Text('Trip Overview'),
            content: Column(
              children: [
                const Text('How many jobs were in this trip?'),
                DropdownButton<int>(
                  value: jobCount,
                  isExpanded: true,
                  items: List.generate(13, (i) => i + 3).map((val) => DropdownMenuItem(value: val, child: Text('$val Jobs'))).toList(),
                  onChanged: (val) {
                    setState(() {
                      jobCount = val!;
                      trip.jobs = List.generate(jobCount, (index) => JobEntry());
                    });
                  },
                ),
                TextField(
                  decoration: const InputDecoration(labelText: 'Total Miles Driven'),
                  keyboardType: TextInputType.number,
                  onChanged: (val) => trip.totalMiles = double.tryParse(val) ?? 0.0,
                ),
              ],
            ),
          ),

          // STEP 2: JOB DETAILS LOOP
          Step(
            isActive: _currentStep >= 1,
            title: const Text('Enter Job Details'),
            content: Column(
              children: List.generate(jobCount, (index) {
                return Card(
                  color: Colors.white,
                  elevation: 2,
                  margin: const EdgeInsets.only(bottom: 15),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('JOB #${index + 1}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blueGrey)),
                        TextField(
                          decoration: const InputDecoration(labelText: 'Zip Code'),
                          onChanged: (v) => trip.jobs[index].zipCode = v,
                        ),
                        TextField(
                          decoration: const InputDecoration(labelText: 'Cubic Feet'),
                          keyboardType: TextInputType.number,
                          onChanged: (v) => trip.jobs[index].cubicFeet = int.tryParse(v) ?? 0,
                        ),
                        const SizedBox(height: 10),
                        DropdownButton<String>(
                          value: trip.jobs[index].paymentTo,
                          isExpanded: true,
                          items: ['Company', 'Driver'].map((s) => DropdownMenuItem(value: s, child: Text('Payment went to: $s'))).toList(),
                          onChanged: (v) => setState(() => trip.jobs[index].paymentTo = v!),
                        ),
                        TextField(
                          decoration: const InputDecoration(labelText: 'Amount Collected \$'),
                          keyboardType: TextInputType.number,
                          onChanged: (v) => trip.jobs[index].amountCollected = double.tryParse(v) ?? 0.0,
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),

          // STEP 3: SUMMARY & MATH
          Step(
            isActive: _currentStep >= 2,
            title: const Text('Final Review'),
            content: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(8)),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [const Text('Total Miles:'), Text('${trip.totalMiles}')],
                  ),
                  const Divider(),
                  const Text('Estimated Paycheck Amount:', style: TextStyle(fontSize: 16)),
                  Text(
                    '\$${trip.calculateFinalCheck().toStringAsFixed(2)}',
                    style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.green),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () {
                      // Save to Firebase logic goes here
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.black, foregroundColor: Colors.white),
                    child: const Text('SUBMIT SETTLEMENT'),
                  )
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}