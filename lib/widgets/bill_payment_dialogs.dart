import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/bill_model.dart';
import '../services/firestore_service.dart';
import 'app_toast.dart';

/// Shared dialogs and helpers for checkbox-based fee collection and editing.
class BillPaymentDialogs {
  static const List<String> paymentMethods = [
    'Cash',
    'UPI',
    'Bank Transfer',
  ];

  static String formatDate(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return "${d.day.toString().padLeft(2, '0')} ${months[d.month - 1]} ${d.year}";
  }

  static DateTime _clampDate(DateTime d, DateTime min, DateTime max) {
    if (d.isBefore(min)) return min;
    if (d.isAfter(max)) return max;
    return d;
  }

  static String normalizeMethod(String? method) {
    return FirestoreService.normalizePaymentMethod(method);
  }

  static IconData _methodIcon(String method) {
    switch (method) {
      case 'Cash':
        return Icons.payments_rounded;
      case 'UPI':
        return Icons.qr_code_2_rounded;
      case 'Bank Transfer':
      default:
        return Icons.account_balance_rounded;
    }
  }

  static Color _methodColor(String method) {
    switch (method) {
      case 'Cash':
        return const Color(0xFF16A34A);
      case 'UPI':
        return const Color(0xFF003896);
      case 'Bank Transfer':
      default:
        return const Color(0xFF7C3AED);
    }
  }

  /// Opens a modal dialog for marking a bill/installment as Paid:
  /// 1. Select the date when the bill was paid
  /// 2. Select payment method (Cash, UPI, or Bank Transfer)
  /// 3. Tap "Mark as Done"
  static Future<({DateTime paidDate, String paymentMethod})?> showMarkAsPaidDialog(
    BuildContext context, {
    required String billTitle,
    required double amount,
    double? baseAmount,
    double? defaulterAmount,
    DateTime? initialPaidDate,
    String? initialPaymentMethod,
  }) async {
    DateTime selectedPaidDate = initialPaidDate ?? DateTime.now();
    String selectedMethod = (initialPaymentMethod != null && initialPaymentMethod.trim().isNotEmpty)
        ? normalizeMethod(initialPaymentMethod)
        : 'Cash';

    return showDialog<({DateTime paidDate, String paymentMethod})>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: Colors.white,
          insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Mark Bill as Paid",
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            Text(
                              (defaulterAmount != null && defaulterAmount > 0 && baseAmount != null)
                                  ? "$billTitle • Base ₹${baseAmount.toStringAsFixed(0)} + Fine ₹${defaulterAmount.toStringAsFixed(0)} = ₹${amount.toStringAsFixed(0)}"
                                  : "$billTitle • ₹${amount.toStringAsFixed(0)}",
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: (defaulterAmount != null && defaulterAmount > 0)
                                    ? const Color(0xFFDC2626)
                                    : const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B), size: 20),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // 1. Date Paid Picker
                  Text(
                    "Date Paid",
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: () async {
                      final first = DateTime(2020);
                      final last = DateTime(2035);
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _clampDate(selectedPaidDate, first, last),
                        firstDate: first,
                        lastDate: last,
                      );
                      if (picked != null) {
                        setDialogState(() => selectedPaidDate = picked);
                      }
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_today_rounded, size: 17, color: Color(0xFF003896)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              formatDate(selectedPaidDate),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          Text(
                            "Change",
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF003896),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 2. Payment Method Selector (Cash, UPI, Bank Transfer)
                  Text(
                    "Payment Method",
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildMethodSelector(
                    selectedMethod: selectedMethod,
                    onSelect: (m) => setDialogState(() => selectedMethod = m),
                  ),
                  const SizedBox(height: 22),

                  // 3. Actions
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                          ),
                          child: Text(
                            "Cancel",
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: const Color(0xFF475569),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx, (
                              paidDate: selectedPaidDate,
                              paymentMethod: selectedMethod,
                            ));
                          },
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: Text(
                            "Mark as Done",
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF16A34A),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Toggles a Firestore bill's paid status via checkbox.
  static Future<void> handleBillCheckboxToggle(
    BuildContext context, {
    required BillModel bill,
  }) async {
    if (bill.isPaid) {
      try {
        await FirestoreService().markBillAsUnpaid(bill.id);
        if (context.mounted) {
          AppToast.showSuccess(context, "${bill.displayName} marked as Unpaid.");
        }
      } catch (e) {
        if (context.mounted) {
          AppToast.showError(context, "Failed to update bill: $e");
        }
      }
      return;
    }

    final result = await showMarkAsPaidDialog(
      context,
      billTitle: bill.displayName,
      amount: bill.balance > 0 ? bill.balance : bill.totalPayable,
      baseAmount: bill.amount,
      defaulterAmount: bill.defaulterAmount,
      initialPaymentMethod: bill.paymentMethod,
    );

    if (result == null) return;

    try {
      final receiptNo = await FirestoreService().markBillAsPaid(
        billId: bill.id,
        paidDate: result.paidDate,
        paymentMethod: result.paymentMethod,
      );
      if (context.mounted) {
        AppToast.showSuccess(
          context,
          "${bill.displayName} marked as Paid via ${result.paymentMethod}!${receiptNo.isNotEmpty ? ' Receipt #$receiptNo' : ''}",
        );
      }
    } catch (e) {
      if (context.mounted) {
        AppToast.showError(context, "Failed to mark bill as paid: $e");
      }
    }
  }

  /// Opens the Edit Bill dialog allowing edits ONLY to:
  /// 1. Name of the bill
  /// 2. Date it is supposed to be paid (dueDate)
  /// 3. Payment method (Cash, UPI, Bank Transfer)
  /// 4. Whether it is paid or not (+ paid date when paid)
  static String _fmtNum(double v) {
    return v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
  }

  static Future<void> showEditBillDialog(
    BuildContext context, {
    required BillModel bill,
  }) async {
    final nameController = TextEditingController(text: bill.displayName);
    final amountController = TextEditingController(text: _fmtNum(bill.amount));
    final penaltyController = TextEditingController(text: _fmtNum(bill.defaulterAmount));
    bool penaltyManuallyEdited = bill.isPenaltyEdited;
    DateTime selectedDueDate = bill.dueDate;
    bool isPaid = bill.isPaid;
    String selectedMethod = (bill.paymentMethod != null && bill.paymentMethod!.trim().isNotEmpty)
        ? normalizeMethod(bill.paymentMethod)
        : 'Cash';
    DateTime selectedPaidDate = (bill.paidDate != null && bill.paidDate!.trim().isNotEmpty)
        ? (DateTime.tryParse(bill.paidDate!.trim()) ?? DateTime.now())
        : DateTime.now();
    bool isSaving = false;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: Colors.white,
          insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.edit_note_rounded, color: Color(0xFF003896), size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Edit Bill Details",
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            Text(
                              "${bill.studentName} • Total ₹${_fmtNum((double.tryParse(amountController.text.trim()) ?? bill.amount) + (double.tryParse(penaltyController.text.trim()) ?? 0.0))}",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: isSaving ? null : () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B), size: 20),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // 1. Name of the Bill
                  Text(
                    "Name of the Bill",
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: nameController,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF0F172A),
                    ),
                    decoration: InputDecoration(
                      hintText: "e.g. First Installment, October Rent",
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFF003896), width: 1.6),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 2. Base Amount & Penalty/Fine Amount (both editable)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Base Amount (₹)",
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF334155),
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: amountController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                              ],
                              onChanged: (_) => setDialogState(() {}),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF0F172A),
                              ),
                              decoration: InputDecoration(
                                prefixText: "₹ ",
                                prefixStyle: GoogleFonts.plusJakartaSans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF003896),
                                ),
                                hintText: "25000",
                                filled: true,
                                fillColor: const Color(0xFFF8FAFC),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: Color(0xFF003896), width: 1.6),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Text(
                                    "Penalty / Fine (₹)",
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFFDC2626),
                                    ),
                                  ),
                                ),
                                if (penaltyManuallyEdited && !isPaid)
                                  GestureDetector(
                                    onTap: () {
                                      final autoFee = BillModel.calculateDefaulterFee(
                                        BillModel.daysOverdueFor(selectedDueDate),
                                      );
                                      setDialogState(() {
                                        penaltyManuallyEdited = false;
                                        penaltyController.text = _fmtNum(autoFee);
                                      });
                                    },
                                    child: Text(
                                      "Auto",
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: const Color(0xFF003896),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: penaltyController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                              ],
                              onChanged: (_) => setDialogState(() {
                                penaltyManuallyEdited = true;
                              }),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFFDC2626),
                              ),
                              decoration: InputDecoration(
                                prefixText: "₹ ",
                                prefixStyle: GoogleFonts.plusJakartaSans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFFDC2626),
                                ),
                                hintText: "0",
                                filled: true,
                                fillColor: const Color(0xFFFFF5F5),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: Color(0xFFFCA5A5)),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: Color(0xFFFCA5A5)),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: Color(0xFFDC2626), width: 1.6),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Builder(
                    builder: (_) {
                      final baseVal = double.tryParse(amountController.text.trim()) ?? 0.0;
                      final fineVal = double.tryParse(penaltyController.text.trim()) ?? 0.0;
                      final sumVal = baseVal + fineVal;
                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: fineVal > 0 ? const Color(0xFFFEF2F2) : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: fineVal > 0 ? const Color(0xFFFECACA) : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                "Base ₹${_fmtNum(baseVal)} + Fine ₹${_fmtNum(fineVal)}",
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF475569),
                                ),
                              ),
                            ),
                            Text(
                              "${isPaid ? 'Total Paid' : 'Total Pending'}: ₹${_fmtNum(sumVal)}",
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: fineVal > 0 ? const Color(0xFFDC2626) : const Color(0xFF003896),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),

                  // 3. Date it is supposed to be paid (Due Date)
                  Text(
                    "Due Date (Date to be Paid)",
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: () async {
                      final first = DateTime(2020);
                      final last = DateTime(2035);
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _clampDate(selectedDueDate, first, last),
                        firstDate: first,
                        lastDate: last,
                      );
                      if (picked != null) {
                        setDialogState(() {
                          selectedDueDate = DateTime(picked.year, picked.month, picked.day, 23, 59, 59);
                          if (!penaltyManuallyEdited && !isPaid) {
                            final autoFee = BillModel.calculateDefaulterFee(
                              BillModel.daysOverdueFor(selectedDueDate),
                            );
                            penaltyController.text = _fmtNum(autoFee);
                          }
                        });
                      }
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.event_rounded, size: 17, color: Color(0xFF003896)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              formatDate(selectedDueDate),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          Text(
                            "Change",
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF003896),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 3. Paid / Unpaid Checkbox
                  InkWell(
                    onTap: () => setDialogState(() => isPaid = !isPaid),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: isPaid ? const Color(0xFFF0FDF4) : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isPaid ? const Color(0xFF86EFAC) : const Color(0xFFCBD5E1),
                          width: isPaid ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Checkbox(
                            value: isPaid,
                            activeColor: const Color(0xFF16A34A),
                            onChanged: (val) {
                              setDialogState(() => isPaid = val ?? false);
                            },
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isPaid ? "Marked as Paid" : "Not Paid (Pending / Defaulter)",
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: isPaid ? const Color(0xFF15803D) : const Color(0xFF0F172A),
                                  ),
                                ),
                                Text(
                                  isPaid
                                      ? "Uncheck to move back to pending / defaulter"
                                      : "Check to mark this bill as paid",
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11.5,
                                    color: const Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 4. Payment Method & Date Paid (shown when Paid is checked)
                  if (isPaid) ...[
                    const SizedBox(height: 16),
                    Text(
                      "Date Paid",
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF334155),
                      ),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () async {
                        final first = DateTime(2020);
                        final last = DateTime(2035);
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _clampDate(selectedPaidDate, first, last),
                          firstDate: first,
                          lastDate: last,
                        );
                        if (picked != null) {
                          setDialogState(() => selectedPaidDate = picked);
                        }
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_today_rounded, size: 16, color: Color(0xFF16A34A)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                formatDate(selectedPaidDate),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                            ),
                            Text(
                              "Change",
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF16A34A),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      "Payment Method",
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF334155),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildMethodSelector(
                      selectedMethod: selectedMethod,
                      onSelect: (m) => setDialogState(() => selectedMethod = m),
                    ),
                  ],

                  const SizedBox(height: 22),

                  // Action Buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: isSaving ? null : () => Navigator.pop(ctx),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                          ),
                          child: Text(
                            "Cancel",
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: const Color(0xFF475569),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          onPressed: isSaving
                              ? null
                              : () async {
                                  final newName = nameController.text.trim();
                                  if (newName.isEmpty) {
                                    AppToast.showError(context, "Please enter a bill name.");
                                    return;
                                  }
                                  final parsedAmount = double.tryParse(amountController.text.trim());
                                  if (parsedAmount == null || parsedAmount <= 0) {
                                    AppToast.showError(context, "Please enter a valid bill amount.");
                                    return;
                                  }
                                  final penaltyText = penaltyController.text.trim();
                                  final parsedPenalty = penaltyText.isEmpty ? 0.0 : double.tryParse(penaltyText);
                                  if (parsedPenalty == null || parsedPenalty < 0) {
                                    AppToast.showError(context, "Please enter a valid penalty amount.");
                                    return;
                                  }
                                  setDialogState(() => isSaving = true);
                                  try {
                                    await FirestoreService().updateBillDetails(
                                      billId: bill.id,
                                      billName: newName,
                                      amount: parsedAmount,
                                      penaltyAmount: parsedPenalty,
                                      isPenaltyEdited: penaltyManuallyEdited,
                                      dueDate: selectedDueDate,
                                      isPaid: isPaid,
                                      paymentMethod: isPaid ? selectedMethod : null,
                                      paidDate: isPaid ? selectedPaidDate : null,
                                    );
                                    if (ctx.mounted) Navigator.pop(ctx);
                                    if (context.mounted) {
                                      AppToast.showSuccess(context, "Bill updated successfully!");
                                    }
                                  } catch (e) {
                                    setDialogState(() => isSaving = false);
                                    if (context.mounted) {
                                      AppToast.showError(context, "Failed to update bill: $e");
                                    }
                                  }
                                },
                          icon: isSaving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.save_rounded, size: 18),
                          label: Text(
                            isSaving ? "Saving..." : "Save Changes",
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF003896),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static Widget _buildMethodSelector({
    required String selectedMethod,
    required ValueChanged<String> onSelect,
  }) {
    return Row(
      children: paymentMethods.map((method) {
        final isSelected = selectedMethod == method;
        final color = _methodColor(method);
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: method == paymentMethods.last ? 0 : 8),
            child: InkWell(
              onTap: () => onSelect(method),
              borderRadius: BorderRadius.circular(12),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
                decoration: BoxDecoration(
                  color: isSelected ? color.withValues(alpha: 0.1) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected ? color : const Color(0xFFCBD5E1),
                    width: isSelected ? 1.8 : 1,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_methodIcon(method), size: 20, color: isSelected ? color : const Color(0xFF64748B)),
                    const SizedBox(height: 5),
                    Text(
                      method,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                        color: isSelected ? color : const Color(0xFF475569),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  /// Compact, consistent "Mark as Paid / Paid" checkbox pill for bill cards.
  static Widget buildPaidCheckboxControl({
    required bool isPaid,
    required VoidCallback onTap,
    bool isDisabled = false,
  }) {
    return InkWell(
      onTap: isDisabled ? null : onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isPaid ? const Color(0xFFDCFCE7) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isPaid ? const Color(0xFF16A34A) : const Color(0xFFCBD5E1),
            width: isPaid ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: Checkbox(
                value: isPaid,
                activeColor: const Color(0xFF16A34A),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                onChanged: isDisabled ? null : (_) => onTap(),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              isPaid ? "Paid" : "Mark Paid",
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: isPaid ? const Color(0xFF15803D) : const Color(0xFF334155),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
