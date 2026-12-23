import 'package:flutter_test/flutter_test.dart';
import 'package:lakshya_residency/models/bill_model.dart';
import 'package:lakshya_residency/services/payment_receipt_pdf_service.dart';

void main() {
  group('Payment Workflow BillModel Unit Tests', () {
    test('Correctly identifies Bank Transfer payment method', () {
      final bill = BillModel(
        id: 'bill_001',
        studentId: 'stud_123',
        studentName: 'Aman Kumar',
        studentEmail: 'aman@example.com',
        building: 'Lakshya Tower A',
        room: '204',
        billType: 'Hostel Fees',
        billingMonth: 'First Installment',
        amount: 8500.0,
        paidAmount: 8500.0,
        dueDate: DateTime.now().add(const Duration(days: 5)),
        status: 'Paid',
        invoiceNo: 'INV-2026-001',
        paymentMethod: 'Bank Transfer',
        paidDate: DateTime.now().toIso8601String(),
      );

      expect(bill.isBankTransfer, isTrue);
      expect(bill.isUpi, isFalse);
      expect(bill.isCash, isFalse);
      expect(bill.isPaid, isTrue);
      expect(bill.displayName, equals('First Installment'));
      expect(bill.studentEmail, equals('aman@example.com'));
    });

    test('Correctly identifies UPI payment method', () {
      final bill = BillModel(
        id: 'bill_002',
        studentId: 'stud_456',
        studentName: 'Rohan Sharma',
        building: 'Lakshya Tower B',
        room: '102',
        billType: 'Utility Bill',
        billingMonth: 'Mess Bill',
        amount: 3500.0,
        paidAmount: 3500.0,
        dueDate: DateTime.now().add(const Duration(days: 2)),
        status: 'Paid',
        invoiceNo: 'INV-2026-002',
        paymentMethod: 'UPI',
      );

      expect(bill.isBankTransfer, isFalse);
      expect(bill.isUpi, isTrue);
      expect(bill.isCash, isFalse);
      expect(bill.isPaid, isTrue);
    });

    test('Correctly identifies Cash payment method', () {
      final bill = BillModel(
        id: 'bill_003',
        studentId: 'stud_789',
        studentName: 'Priya Verma',
        building: 'Lakshya Tower A',
        room: '305',
        billType: 'Utility Bill',
        billingMonth: 'Electricity Bill',
        amount: 1200.0,
        paidAmount: 1200.0,
        dueDate: DateTime.now().add(const Duration(days: 1)),
        status: 'Paid',
        invoiceNo: 'INV-2026-003',
        paymentMethod: 'Cash',
      );

      expect(bill.isBankTransfer, isFalse);
      expect(bill.isUpi, isFalse);
      expect(bill.isCash, isTrue);
      expect(bill.isPaid, isTrue);
    });

    test('Round-trip serialization toMap and copyWith preserves editable bill fields', () {
      final now = DateTime.now();
      final bill = BillModel(
        id: 'bill_004',
        studentId: 'stud_999',
        studentName: 'Suresh Patel',
        studentEmail: 'suresh@domain.com',
        building: 'Lakshya Tower C',
        room: '401',
        billType: 'Security Deposit',
        billingMonth: 'Security Deposit',
        amount: 10000.0,
        paidAmount: 0.0,
        dueDate: now.add(const Duration(days: 10)),
        status: 'Pending',
        invoiceNo: 'INV-2026-004',
      );

      final map = bill.toMap();
      expect(map['studentEmail'], equals('suresh@domain.com'));
      expect(map['billingMonth'], equals('Security Deposit'));

      // Admin marks bill paid via checkbox and edits name/dueDate
      final updatedBill = bill.copyWith(
        billingMonth: 'Refundable Security Deposit',
        status: 'Paid',
        paidAmount: 10000.0,
        paymentMethod: 'UPI',
        paidDate: now.toIso8601String(),
      );
      expect(updatedBill.status, equals('Paid'));
      expect(updatedBill.isPaid, isTrue);
      expect(updatedBill.displayName, equals('Refundable Security Deposit'));
      expect(updatedBill.isUpi, isTrue);
    });

    test('Defaulter amount defaults to 0.0 for upcoming bills and computes totalPayable correctly', () {
      final bill = BillModel(
        id: 'bill_def_0',
        studentId: 'stud_101',
        studentName: 'Rahul Verma',
        building: 'Lakshya Tower A',
        room: '101',
        billType: 'Mess Charges',
        billingMonth: 'Upcoming Mess',
        amount: 4000.0,
        dueDate: DateTime.now().add(const Duration(days: 10)),
        status: 'Pending',
        invoiceNo: 'INV-TEST-001',
      );

      expect(bill.defaulterAmount, equals(0.0));
      expect(bill.totalPayable, equals(4000.0));
      expect(bill.balance, equals(4000.0));
      expect(bill.isPaid, isFalse);
      expect(bill.isDefaulter, isFalse);
    });

    test('Stored defaulter amount is preserved and added to totalPayable when paid', () {
      final bill = BillModel(
        id: 'bill_def_1',
        studentId: 'stud_102',
        studentName: 'Sneha Roy',
        building: 'Lakshya Tower B',
        room: '202',
        billType: 'Rent',
        billingMonth: 'Installment 2 Rent (Q1)',
        amount: 8000.0,
        defaulterAmount: 500.0,
        paidAmount: 8500.0,
        dueDate: DateTime.now().subtract(const Duration(days: 5)),
        status: 'Paid',
        invoiceNo: 'INV-TEST-002',
      );

      expect(bill.defaulterAmount, equals(500.0));
      expect(bill.totalPayable, equals(8500.0)); // 8000 + 500
      expect(bill.balance, equals(0.0));
      expect(bill.isPaid, isTrue);

      final map = bill.toMap();
      expect(map['defaulterAmount'], equals(500.0));

      final updatedBill = bill.copyWith(defaulterAmount: 750.0);
      expect(updatedBill.defaulterAmount, equals(750.0));
      expect(updatedBill.totalPayable, equals(8750.0));

      final editedAmountBill = bill.copyWith(
        amount: 9500.0,
        paidAmount: 10000.0,
      );
      expect(editedAmountBill.amount, equals(9500.0));
      expect(editedAmountBill.totalPayable, equals(10000.0));
      expect(editedAmountBill.balance, equals(0.0));

      final unpaidEditedAmountBill = BillModel(
        id: 'bill_edit_amt',
        studentId: 'stud_103',
        studentName: 'Aarav Patel',
        building: 'Lakshya Tower B',
        room: '203',
        billType: 'Hostel Fees',
        billingMonth: 'Second Installment',
        amount: 12000.0,
        dueDate: DateTime.now().add(const Duration(days: 10)),
        status: 'Pending',
        invoiceNo: 'INV-TEST-003',
      ).copyWith(amount: 14500.0);
      expect(unpaidEditedAmountBill.amount, equals(14500.0));
      expect(unpaidEditedAmountBill.totalPayable, equals(14500.0));
      expect(unpaidEditedAmountBill.balance, equals(14500.0));
    });

    test('Automatic penalty accrues after 3-day grace and can be manually edited', () {
      expect(BillModel.calculateDefaulterFee(3), equals(0.0));
      expect(BillModel.calculateDefaulterFee(4), equals(100.0));
      expect(BillModel.calculateDefaulterFee(10), equals(700.0));
      expect(BillModel.calculateDefaulterFee(33), equals(3000.0));

      final overdueBill = BillModel(
        id: 'bill_pen_1',
        studentId: 'stud_pen',
        studentName: 'Kiran Verma',
        building: 'Lakshya',
        room: '105',
        billType: 'Hostel Fees',
        billingMonth: 'First Installment',
        amount: 10000.0,
        dueDate: DateTime.now().subtract(const Duration(days: 9)),
        status: 'Pending',
        invoiceNo: 'INV-PEN-001',
      );
      expect(overdueBill.isDefaulter, isTrue);
      expect(overdueBill.defaulterAmount, greaterThan(0.0));
      expect(overdueBill.balance, equals(overdueBill.amount + overdueBill.defaulterAmount));

      final waivedOrEdited = overdueBill.copyWith(
        amount: 11000.0,
        defaulterAmount: 250.0,
        isPenaltyEdited: true,
      );
      expect(waivedOrEdited.defaulterAmount, equals(250.0));
      expect(waivedOrEdited.totalPayable, equals(11250.0));
      expect(waivedOrEdited.balance, equals(11250.0));
      expect(waivedOrEdited.toMap()['penaltyEdited'], isTrue);
    });

    test('PaymentReceiptData and PDF generation executes cleanly for letterhead format', () async {
      TestWidgetsFlutterBinding.ensureInitialized();

      final receiptData = PaymentReceiptData(
        receiptNo: 'INV-2026-TEST',
        billIssueDate: '01/03/2026',
        headerDate: '01/03/2026',
        payeeName: 'Kunal Sharma',
        contactNumber: '9876543210',
        email: 'kunal@example.com',
        buildingAddress: 'Lakshya Tower A, Kota',
        roomAndBed: 'Room 302, Bed A',
        billTitle: 'Installment 1 - Hostel Rent 2026',
        billInformedDate: '01/03/2026',
        paymentType: 'Rent',
        paymentMethod: 'UPI',
        baseAmount: 10000.0,
        defaulterAmount: 300.0,
        amount: 10000.0,
        totalAmount: 10300.0,
        paidAmount: 10300.0,
        balanceAmount: 0.0,
        deadline: '10/03/2026',
        paidOn: '05/03/2026',
        paymentStatus: 'PAID',
        transactionRef: 'UPI1234567890',
      );

      expect(receiptData.billTitle, equals('Installment 1 - Hostel Rent 2026'));
      expect(receiptData.defaulterAmount, equals(300.0));
      expect(receiptData.totalAmount, equals(10300.0));
      expect(receiptData.isPaid, isTrue);
      expect(receiptData.headerDate, equals('01/03/2026'));

      final pdfBytes = await PaymentReceiptPdfService.generateReceiptPdf(receiptData);
      expect(pdfBytes, isNotEmpty);
      expect(pdfBytes.length, greaterThan(1000));
    });
  });
}

