import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../widgets/admin_drawer.dart';
import '../../models/student_profile_model.dart';
import '../../models/user_role_model.dart';
import '../../services/firestore_service.dart';
import '../../services/email_service.dart';
import '../student_onboarding_screen.dart';
import 'student_profile_detail_screen.dart';
import 'dashboard_screen.dart';
import '../../widgets/app_toast.dart';
import '../../services/academic_year_service.dart';

class StudentsDirectoryScreen extends StatefulWidget {
  final AppUser? currentUser;
  final String? initialBuilding;
  final bool initialShowDeletionRequests;

  const StudentsDirectoryScreen({
    super.key,
    this.currentUser,
    this.initialBuilding,
    this.initialShowDeletionRequests = false,
  });

  @override
  State<StudentsDirectoryScreen> createState() => _StudentsDirectoryScreenState();
}

class _StudentsDirectoryScreenState extends State<StudentsDirectoryScreen> {
  String _selectedBuilding = "All Buildings";
  bool _isSearching = false;
  String _searchQuery = "";
  final TextEditingController _searchController = TextEditingController();
  bool _showDeletionRequestsOnly = false;

  @override
  void initState() {
    super.initState();
    _showDeletionRequestsOnly = widget.initialShowDeletionRequests;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FirestoreService().cleanupDuplicateStudentProfiles();
    });
    if (widget.initialBuilding != null && widget.initialBuilding!.isNotEmpty) {
      // Find matching item or set directly
      for (final b in _buildings) {
        if (b.toLowerCase().contains(widget.initialBuilding!.toLowerCase()) ||
            widget.initialBuilding!.toLowerCase().contains(b.toLowerCase())) {
          _selectedBuilding = b;
          break;
        }
      }
    }
  }

  final List<String> _buildings = [
    "All Buildings",
    "Lakshya",
    "Shivalya",
    "Ishaan",
    "Univ homes",
    "Tirupati",
    "Rameshwaram",
    "Livano",
    "Somnath",
  ];

  List<StudentProfile> _filterStudents(List<StudentProfile> students, {String? academicYear}) {
    final year = academicYear ?? AcademicYearService.instance.selectedYear;
    return students.where((student) {
      // Deletion Requests filter toggle
      if (_showDeletionRequestsOnly && !student.deletionRequested) {
        return false;
      }

      // Academic Year Filter: students only appear in years they were enrolled for.
      // Moved-out students appear in historical years with a badge, but never in future years.
      if (!student.isEnrolledInAcademicYear(year)) {
        return false;
      }

      // Building Filter
      if (_selectedBuilding != "All Buildings") {
        final bSearch = _selectedBuilding.toLowerCase().replaceAll(" residency", "").replaceAll(" homes", "");
        final sBuilding = student.building.toLowerCase();
        if (!sBuilding.contains(bSearch)) {
          return false;
        }
      }

      // Search Query Filter: matches student name or college roll no
      if (_searchQuery.isNotEmpty) {
        final query = _searchQuery.toLowerCase().trim();
        final matchesName = student.fullName.toLowerCase().contains(query);
        final matchesRollNo = student.registrationNumber.toLowerCase().contains(query);
        final matchesRoom = student.room.toLowerCase().contains(query);
        final matchesPhone = student.phone.toLowerCase().contains(query);
        final matchesEmail = student.email.toLowerCase().contains(query);
        final matchesStudentId = student.studentId.toLowerCase().contains(query) || student.id.toLowerCase().contains(query);
        return matchesName || matchesRollNo || matchesRoom || matchesPhone || matchesEmail || matchesStudentId;
      }

      return true;
    }).toList();
  }

  void _showSnackbar(String msg, {bool isSuccess = true}) {
    AppToast.show(context, msg, isSuccess: isSuccess);
  }

  String _formatDate(DateTime dt) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return "${dt.day} ${months[dt.month - 1]} ${dt.year}";
  }

  Widget _buildDeleteWarningPoint(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.close_rounded, size: 14, color: Color(0xFFDC2626)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: const Color(0xFF475569),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteStudent(StudentProfile student) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEE2E2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.delete_forever_rounded, color: Color(0xFFDC2626), size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                "Delete Student Profile",
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  color: const Color(0xFF0F172A),
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (student.deletionRequested)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1F2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFECDD3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, color: Color(0xFFE11D48), size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        "Resident requested account deletion${student.deletionReason?.isNotEmpty == true ? ': ${student.deletionReason!}' : ''}",
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF9F1239),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Text.rich(
              TextSpan(
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13.5,
                  color: const Color(0xFF475569),
                  height: 1.45,
                ),
                children: [
                  const TextSpan(text: "Are you sure you want to permanently delete "),
                  TextSpan(
                    text: "${student.fullName} (${student.displayRollNo})",
                    style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                  ),
                  const TextSpan(text: " from "),
                  TextSpan(
                    text: "${student.building}, ${student.displayRoomAndBed}",
                    style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF003896)),
                  ),
                  const TextSpan(text: "?\n\nThis will permanently delete:"),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDeleteWarningPoint("Resident profile and login credentials"),
                  _buildDeleteWarningPoint("All issued bills, invoices, and payment receipts"),
                  _buildDeleteWarningPoint("Complaints, tickets, and personal notes"),
                  _buildDeleteWarningPoint("Room and bed occupancy records"),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              "⚠️ This action is permanent and cannot be undone.",
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: const Color(0xFFDC2626),
              ),
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text(
              "Cancel",
              style: GoogleFonts.plusJakartaSans(
                color: const Color(0xFF64748B),
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            child: Text(
              "Permanently Delete",
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );

    if (shouldDelete == true && mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text("Deleting student profile..."),
                ],
              ),
            ),
          ),
        ),
      );

      try {
        await FirestoreService().deleteStudentProfile(student.id);
        if (mounted) Navigator.pop(context); // close loader
        if (mounted) {
          _showSnackbar("${student.fullName} has been permanently deleted from directory.", isSuccess: true);
        }
      } catch (e) {
        if (mounted) Navigator.pop(context);
        if (mounted) {
          _showSnackbar("Failed to delete student: $e", isSuccess: false);
        }
      }
    }
  }

  Future<void> _dismissDeletionRequest(StudentProfile student) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          "Dismiss Deletion Request?",
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        content: Text(
          "This will clear the deletion request for ${student.fullName}. The student profile will remain active.",
          style: GoogleFonts.plusJakartaSans(fontSize: 13, color: const Color(0xFF475569)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text("Cancel", style: GoogleFonts.plusJakartaSans(color: const Color(0xFF64748B))),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F172A),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text("Dismiss Request", style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await FirestoreService().dismissDeletionRequest(student.id, userId: student.studentId);
        if (mounted) {
          _showSnackbar("Deletion request dismissed for ${student.fullName}.");
        }
      } catch (e) {
        if (mounted) {
          _showSnackbar("Failed to dismiss request: $e", isSuccess: false);
        }
      }
    }
  }

  void _openSendBillBottomSheet(StudentProfile student) {
    final amountController = TextEditingController(
      text: student.monthlyRent.replaceAll(',', '').trim().isNotEmpty
          ? student.monthlyRent.replaceAll(',', '').trim()
          : "12500",
    );
    final noteController = TextEditingController(text: "Hostel Rent");
    String billType = "Hostel Rent";
    DateTime selectedDueDate = DateTime.now();
    bool isSending = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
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
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F0FE),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.receipt_long_rounded, color: Color(0xFF003896)),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Issue Bill / Invoice",
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            "To: ${student.fullName} (${student.room})",
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12.5,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Bill Type selector
                  Text(
                    "Bill Category",
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: billType,
                        isExpanded: true,
                        items: ["Hostel Rent", "Security Deposit", "Electricity", "Mess Fee", "Maintenance Fee", "WiFi Subscription"].map((t) {
                          return DropdownMenuItem(value: t, child: Text(t));
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setModalState(() => billType = val);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  Text(
                    "Bill Amount (₹)",
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: amountController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      prefixText: "₹ ",
                      hintText: "Enter amount",
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    "Bill Description / Month",
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: noteController,
                    decoration: InputDecoration(
                      hintText: "e.g. October Rent & Mess",
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    "Due Date (Date of Payment)",
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: selectedDueDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) {
                        setModalState(() => selectedDueDate = picked);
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
                          const Icon(Icons.calendar_today_rounded, size: 17, color: Color(0xFF003896)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              "${selectedDueDate.day.toString().padLeft(2, '0')}/${selectedDueDate.month.toString().padLeft(2, '0')}/${selectedDueDate.year}",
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
                              color: const Color(0xFF003896),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: isSending
                          ? null
                          : () async {
                              final amt = double.tryParse(amountController.text.trim()) ?? 0.0;
                              if (amt <= 0) {
                                _showSnackbar("Please enter a valid amount", isSuccess: false);
                                return;
                              }
                              setModalState(() => isSending = true);
                              final billName = noteController.text.trim().isNotEmpty
                                  ? noteController.text.trim()
                                  : billType;
                              final billId = 'INV-${DateTime.now().millisecondsSinceEpoch.toString().substring(5)}';
                              final dueDate = selectedDueDate;
                              final isHostel = billType.toLowerCase().contains("deposit") ||
                                  billType.toLowerCase().contains("rent") ||
                                  billType.toLowerCase().contains("installment");
                              final category = isHostel ? "Hostel rent/security deposit" : "Utility bill";

                              setModalState(() => isSending = true);
                              try {
                                await FirestoreService().issueBill({
                                  'studentId': student.id,
                                  'studentDocId': student.id,
                                  'studentUid': student.studentId.isNotEmpty ? student.studentId : student.id,
                                  'userId': student.studentId.isNotEmpty ? student.studentId : student.id,
                                  'studentName': student.fullName,
                                  'phone': student.phone,
                                  'studentPhone': student.phone,
                                  'building': student.building,
                                  'room': student.room,
                                  'bed': student.bedNumber,
                                  'bedNumber': student.bedNumber,
                                  'regNo': student.registrationNumber,
                                  'registrationNumber': student.registrationNumber,
                                  'billType': billType,
                                  'billCategory': category,
                                  'billingMonth': billName,
                                  'amount': amt,
                                  'paidAmount': 0.0,
                                  'dueDate': Timestamp.fromDate(dueDate),
                                  'status': 'Pending',
                                  'paymentStatus': 'Unpaid',
                                  'invoiceNo': billId,
                                  'avatarUrl': student.photoUrl ?? '',
                                  'studentEmail': student.email,
                                  'email': student.email,
                                });

                                // Dispatch student notification
                                await FirestoreService().sendStudentNotification(
                                  studentId: student.id,
                                  studentUid: student.studentId.isNotEmpty ? student.studentId : student.id,
                                  regNo: student.registrationNumber,
                                  studentName: student.fullName,
                                  title: "New Bill: $billName (₹${amt.toStringAsFixed(0)})",
                                  message:
                                      "A new $category for $billName (₹${amt.toStringAsFixed(0)}) has been issued for your Room ${student.room} (${student.building}). Due date: ${dueDate.day}/${dueDate.month}/${dueDate.year}.",
                                  category: "Payment",
                                  targetBuilding: student.building,
                                  targetRoom: student.room,
                                  metadata: {
                                    'invoiceNo': billId,
                                    'amount': amt,
                                    'dueDate': dueDate.toIso8601String(),
                                    'billCategory': category,
                                    'billName': billName,
                                  },
                                );

                                // Dispatch email if available
                                if (student.email.isNotEmpty) {
                                  EmailService().sendBillInvoiceEmail(
                                    studentEmail: student.email,
                                    studentName: student.fullName,
                                    billName: billName,
                                    billCategory: category,
                                    amount: amt,
                                    dueDate: dueDate,
                                    invoiceNo: billId,
                                    building: student.building,
                                    room: student.room,
                                  );
                                }

                                if (context.mounted) {
                                  Navigator.pop(context);
                                  _showSnackbar("Invoice of ₹${amt.toStringAsFixed(0)} issued for ${student.fullName}!");
                                }
                              } catch (e) {
                                setModalState(() => isSending = false);
                                _showSnackbar("Error issuing bill: $e", isSuccess: false);
                              }
                            },
                      icon: isSending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.send_rounded, size: 18),
                      label: Text(
                        "Generate & Issue Invoice",
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF003896),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
          },
        );
      },
    );
  }


  void _openStudentProfileScreen(StudentProfile student, {int initialSectionIndex = 0}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => StudentProfileDetailScreen(
          student: student,
          currentUser: widget.currentUser,
          initialSectionIndex: initialSectionIndex,
        ),
      ),
    );
  }


  Widget _buildStudentCard(StudentProfile student) {
    final initials = student.firstName.isNotEmpty && student.fullName.split(' ').length > 1
        ? "${student.fullName.split(' ')[0][0]}${student.fullName.split(' ')[1][0]}".toUpperCase()
        : (student.fullName.isNotEmpty ? student.fullName.substring(0, 1).toUpperCase() : "ST");

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: InkWell(
        onTap: () => _openStudentProfileScreen(student, initialSectionIndex: 0),
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Header Row (Avatar, Name, Status, Chevron)
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: const Color(0xFF003896),
                    backgroundImage: student.photoUrl != null && student.photoUrl!.isNotEmpty
                        ? NetworkImage(student.photoUrl!)
                        : null,
                    child: student.photoUrl == null || student.photoUrl!.isEmpty
                        ? Text(
                            initials,
                            style: GoogleFonts.plusJakartaSans(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                student.fullName.isNotEmpty ? student.fullName : "Student",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: student.isMovedOut ? const Color(0xFFFEF2F2) : const Color(0xFFDCFCE7),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: student.isMovedOut ? const Color(0xFFFECACA) : const Color(0xFFBBF7D0),
                                ),
                              ),
                              child: Text(
                                student.isMovedOut
                                    ? "Moved Out${student.movedOutYear != null ? ' (${student.movedOutYear})' : ''}"
                                    : student.status,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: student.isMovedOut ? const Color(0xFFDC2626) : const Color(0xFF15803D),
                                ),
                              ),
                            ),
                            if (student.deletionRequested) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF2F2),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: const Color(0xFFFECACA)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.warning_amber_rounded, size: 12, color: Color(0xFFDC2626)),
                                    const SizedBox(width: 4),
                                    Text(
                                      "Deletion Requested",
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: const Color(0xFFDC2626),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFFBFDBFE)),
                              ),
                              child: Text(
                                student.displayRollNo,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF1D4ED8),
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                "${student.building} • ${student.displayRoomAndBed}",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          "${student.phone} • ${student.email}",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            color: const Color(0xFF94A3B8),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Color(0xFF94A3B8),
                    size: 22,
                  ),
                ],
              ),

              if (student.deletionRequested) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF1F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFECDD3)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.person_remove_rounded, color: Color(0xFFE11D48), size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Resident requested account deletion${student.deletionRequestedAt != null ? ' on ${_formatDate(student.deletionRequestedAt!)}' : ''}",
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF9F1239),
                              ),
                            ),
                            if (student.deletionReason != null && student.deletionReason!.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                "Reason: ${student.deletionReason}",
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5,
                                  color: const Color(0xFFBE123C),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 14),
              const Divider(height: 1, color: Color(0xFFF1F5F9)),
              const SizedBox(height: 12),

              // Bottom Actions Footer Row
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Shared Notes Left Link
                  InkWell(
                    onTap: () => _openStudentProfileScreen(student, initialSectionIndex: 1),
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4.0),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.notes_rounded,
                            size: 16,
                            color: Color(0xFF64748B),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            "${student.notes.length} notes",
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Action Buttons Right (Send Bill & Profile)
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        alignment: WrapAlignment.end,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          // Deletion Request Actions
                          if (student.deletionRequested && (widget.currentUser?.canEditStudents ?? true)) ...[
                            ElevatedButton.icon(
                              onPressed: () => _confirmDeleteStudent(student),
                              icon: const Icon(
                                Icons.delete_forever_rounded,
                                size: 15,
                                color: Colors.white,
                              ),
                              label: Text(
                                "Delete",
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFDC2626),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                elevation: 0,
                              ),
                            ),
                            OutlinedButton(
                              onPressed: () => _dismissDeletionRequest(student),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: Color(0xFFCBD5E1)),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: Text(
                                "Dismiss",
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                            ),
                          ],

                          // Only Super Admin can issue bills directly from Directory
                          if (widget.currentUser?.canManagePayments ?? true)
                            OutlinedButton.icon(
                              onPressed: () => _openSendBillBottomSheet(student),
                              icon: const Icon(
                                Icons.receipt_long_outlined,
                                size: 14,
                                color: Color(0xFF003896),
                              ),
                              label: Text(
                                "Send Bill",
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF003896),
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: Color(0xFFBFDBFE)),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                            ),
                          ElevatedButton.icon(
                            onPressed: () => _openStudentProfileScreen(student, initialSectionIndex: 0),
                            icon: const Icon(
                              Icons.account_circle_outlined,
                              size: 15,
                              color: Colors.white,
                            ),
                            label: Text(
                              "Profile",
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF003896),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              elevation: 0,
                            ),
                          ),
                          if (widget.currentUser?.canEditStudents ?? true)
                            PopupMenuButton<String>(
                              icon: const Icon(Icons.more_vert_rounded, size: 20, color: Color(0xFF64748B)),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              onSelected: (val) {
                                if (val == 'delete') {
                                  _confirmDeleteStudent(student);
                                }
                              },
                              itemBuilder: (ctx) => [
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Row(
                                    children: [
                                      const Icon(Icons.delete_forever_rounded, color: Color(0xFFDC2626), size: 18),
                                      const SizedBox(width: 8),
                                      Text(
                                        "Delete Resident",
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFFDC2626),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleBackToDashboard() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (context) => DashboardScreen(currentUser: widget.currentUser),
        ),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: Navigator.of(context).canPop(),
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleBackToDashboard();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAF9),
        drawer: AdminDrawer(activeItem: "Students Directory", currentUser: widget.currentUser),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 1,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF0F172A), size: 20),
            tooltip: "Back to Dashboard",
            onPressed: _handleBackToDashboard,
          ),
          title: _isSearching
              ? TextField(
                  controller: _searchController,
                  autofocus: true,
                  onChanged: (val) {
                    setState(() {
                      _searchQuery = val;
                    });
                  },
                  decoration: InputDecoration(
                    hintText: "Search by student name or roll no...",
                    hintStyle: GoogleFonts.plusJakartaSans(fontSize: 14, color: Colors.grey[500]),
                    border: InputBorder.none,
                  ),
                  style: GoogleFonts.plusJakartaSans(fontSize: 15),
                )
              : Text(
                  "Students Directory",
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
                ),
          actions: [
            IconButton(
              icon: Icon(_isSearching ? Icons.close_rounded : Icons.search_rounded, color: const Color(0xFF0F172A)),
              onPressed: () {
                setState(() {
                  if (_isSearching) {
                    _isSearching = false;
                    _searchQuery = "";
                    _searchController.clear();
                  } else {
                    _isSearching = true;
                  }
                });
              },
            ),
            IconButton(
              icon: const Icon(Icons.person_add_alt_1_rounded, color: Color(0xFF003896)),
              tooltip: "Onboard Student",
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const StudentOnboardingScreen()),
                );
              },
            ),
            Builder(
              builder: (drawerCtx) => IconButton(
                icon: const Icon(Icons.menu_rounded, color: Color(0xFF0F172A), size: 24),
                tooltip: "Open Menu",
                onPressed: () => Scaffold.of(drawerCtx).openDrawer(),
              ),
            ),
            const SizedBox(width: 4),
          ],
        ),
      body: SafeArea(
        child: Column(
          children: [
            // Top Controls Bar (Building Selector)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Row(
                children: [
                  Text(
                    "Building:",
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _selectedBuilding,
                          isExpanded: true,
                          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF003896)),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF0F172A),
                          ),
                          items: _buildings.map((b) {
                            return DropdownMenuItem<String>(
                              value: b,
                              child: Row(
                                children: [
                                  const Icon(Icons.domain_rounded, size: 18, color: Color(0xFF64748B)),
                                  const SizedBox(width: 8),
                                  Text(b),
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (newVal) {
                            if (newVal != null) {
                              setState(() {
                                _selectedBuilding = newVal;
                              });
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const Divider(height: 1, color: Color(0xFFE2E8F0)),

            // Academic Year Banner Indicator
            ValueListenableBuilder<String>(
              valueListenable: AcademicYearService.instance.selectedYearNotifier,
              builder: (context, currentYear, _) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                  decoration: const BoxDecoration(
                    color: Color(0xFFF1F5F9),
                    border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today_rounded, size: 14, color: Color(0xFF0D52CE)),
                      const SizedBox(width: 8),
                      Text(
                        "Academic Year: ",
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF475569),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: Text(
                          currentYear,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF0D52CE),
                          ),
                        ),
                      ),
                      const Spacer(),
                      Builder(
                        builder: (btnCtx) => InkWell(
                          onTap: () => Scaffold.of(btnCtx).openDrawer(),
                          child: Text(
                            "Change Year ▾",
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0D52CE),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),

            // Student List via real-time Firestore stream
            Expanded(
              child: StreamBuilder<List<StudentProfile>>(
                stream: FirestoreService().getStudentsStream(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    final err = snapshot.error.toString();
                    return Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(18),
                              decoration: const BoxDecoration(
                                color: Color(0xFFFEF2F2),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.cloud_off_rounded, size: 48, color: Color(0xFFDC2626)),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              "Database Connection Failed",
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              "Unable to load student records from Cloud Firestore.",
                              textAlign: TextAlign.center,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: SelectableText(
                                err.contains("permission-denied")
                                    ? "Permission Denied: Your account doesn't have read permission in Firestore rules."
                                    : (err.contains("unavailable")
                                        ? "Firestore service is unavailable. Please check internet connection."
                                        : "Details: $err"),
                                textAlign: TextAlign.center,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFB91C1C),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: () {
                                setState(() {});
                              },
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: Text(
                                "Retry Connection",
                                style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF003896),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(color: Color(0xFF003896)),
                    );
                  }

                  final allStudents = snapshot.data ?? [];
                  return ValueListenableBuilder<String>(
                    valueListenable: AcademicYearService.instance.selectedYearNotifier,
                    builder: (context, currentYear, _) {
                      final filtered = _filterStudents(allStudents, academicYear: currentYear);
                      final pendingDeletionCount = allStudents.where((s) => s.deletionRequested).length;

                      Widget content;
                      if (filtered.isEmpty) {
                        content = Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(20),
                                decoration: const BoxDecoration(
                                  color: Color(0xFFEEF2FF),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.people_outline_rounded, size: 44, color: Color(0xFF003896)),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                _showDeletionRequestsOnly
                                    ? "No pending deletion requests"
                                    : (allStudents.isEmpty
                                        ? "No students enrolled yet"
                                        : "No residents for $currentYear"),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _showDeletionRequestsOnly
                                    ? "All student accounts are currently active."
                                    : (allStudents.isEmpty
                                        ? "Onboard your first real resident to get started."
                                        : "No resident records match academic year $currentYear."),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                              if (_showDeletionRequestsOnly) ...[
                                const SizedBox(height: 16),
                                OutlinedButton(
                                  onPressed: () {
                                    setState(() {
                                      _showDeletionRequestsOnly = false;
                                    });
                                  },
                                  child: const Text("Show All Students"),
                                ),
                              ] else if (allStudents.isEmpty) ...[
                                const SizedBox(height: 20),
                                ElevatedButton.icon(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (context) => const StudentOnboardingScreen()),
                                    );
                                  },
                                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                                  label: Text(
                                    "Onboard Student Now",
                                    style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF003896),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      } else {
                        content = ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            return _buildStudentCard(filtered[index]);
                          },
                        );
                      }

                      return Column(
                        children: [
                          if (pendingDeletionCount > 0)
                            Container(
                              width: double.infinity,
                              margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: _showDeletionRequestsOnly ? const Color(0xFFFEF2F2) : const Color(0xFFFFFBEB),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _showDeletionRequestsOnly ? const Color(0xFFFCA5A5) : const Color(0xFFFDE68A),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.warning_amber_rounded,
                                    size: 20,
                                    color: _showDeletionRequestsOnly ? const Color(0xFFDC2626) : const Color(0xFFD97706),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      "$pendingDeletionCount Resident Deletion Request${pendingDeletionCount > 1 ? 's' : ''} Pending Review",
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: _showDeletionRequestsOnly ? const Color(0xFF991B1B) : const Color(0xFF92400E),
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () {
                                      setState(() {
                                        _showDeletionRequestsOnly = !_showDeletionRequestsOnly;
                                      });
                                    },
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    child: Text(
                                      _showDeletionRequestsOnly ? "Show All Students" : "View Requests",
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: _showDeletionRequestsOnly ? const Color(0xFFDC2626) : const Color(0xFFD97706),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          Expanded(child: content),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const StudentOnboardingScreen()),
          );
        },
        backgroundColor: const Color(0xFF003896),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_rounded),
        label: Text(
          "Onboard Student",
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
        ),
      ),
    ),
  );
}
}
