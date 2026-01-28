class JobEntry {
  String zipCode = '';
  int cubicFeet = 0;
  String stickerColor = '';
  String paymentTo = 'Company'; // Options: 'Company' or 'Driver'
  double amountCollected = 0.0;
  String? bolPath; // Bill of Lading file path
  String? inventoryPath; // Inventory file path
}

class TripSettlement {
  double totalMiles = 0.0;
  double mileRate = 0.65;
  double cuFtRate = 0.65;
  
  List<JobEntry> jobs = [];

  // Expenses to add back
  double totalTolls = 0.0;
  double totalRepairs = 0.0;
  double extraServices = 0.0;

  double calculateFinalCheck() {
    // 1. Calculate work done
    double totalCuFt = jobs.fold(0, (sum, job) => sum + job.cubicFeet);
    double grossPay = (totalMiles * mileRate) + (totalCuFt * cuFtRate);
    
    // 2. Calculate cash the driver already has (Deductions)
    double cashInHand = jobs
        .where((j) => j.paymentTo == 'Driver')
        .fold(0, (sum, job) => sum + job.amountCollected);

    // 3. Final Math: Pay - Cash + Reimbursements
    return (grossPay - cashInHand) + totalTolls + totalRepairs + extraServices;
  }
}