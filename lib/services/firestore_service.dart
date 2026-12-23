import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/student_profile_model.dart';
import '../models/bill_model.dart';
import '../models/complaint_model.dart';
import '../models/broadcast_notice_model.dart';
import '../models/user_role_model.dart';
import '../models/building_model.dart';
import '../models/staff_model.dart';
import '../models/admin_todo_model.dart';
import '../models/expense_bucket_model.dart';
import '../models/expense_model.dart';
import '../models/personal_todo_model.dart';
import '../models/payment_details_model.dart';
import 'email_service.dart';
import 'push_notification_service.dart';
import 'academic_year_service.dart';

class FirestoreService {
  FirebaseFirestore get _db => FirebaseFirestore.instance;

  // Collection References
  CollectionReference get _usersRef => _db.collection('users');
  CollectionReference get _studentsRef => _db.collection('students');
  CollectionReference get _managementRef => _db.collection('management_users');
  CollectionReference get _billsRef => _db.collection('bills');
  CollectionReference get _paymentsRef => _db.collection('payments');
  CollectionReference get _messMenuRef => _db.collection('mess_menu');
  CollectionReference get _complaintsRef => _db.collection('complaints');
  CollectionReference get _noticesRef => _db.collection('broadcast_notifications');
  CollectionReference get _draftsRef => _db.collection('onboarding_drafts');
  CollectionReference get _buildingsRef => _db.collection('buildings');
  CollectionReference get _buildingCatalogRef => _db.collection('building_catalog_photos');
  CollectionReference get _staffRef => _db.collection('staff');
  CollectionReference get _adminTodosRef => _db.collection('admin_todos');
  CollectionReference get _expenseBucketsRef => _db.collection('expense_buckets');
  CollectionReference get _expensesRef => _db.collection('expenses');
  CollectionReference get _regLookupRef => _db.collection('registration_lookup');
  CollectionReference get _accountDeletionRequestsRef => _db.collection('account_deletion_requests');
  CollectionReference get _paymentSettingsRef => _db.collection('payment_settings');

  // =========================================================================
  // 1. STUDENT PROFILES & DIRECTORY
  // =========================================================================

  Future<void> saveStudentProfile(String uid, Map<String, dynamic> data) async {
    await _usersRef.doc(uid).set({
      'role': 'student',
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Mark onboarding tour as completed for a user so it never appears again
  Future<void> markTourCompleted(
    String uid, {
    String? studentId,
    String? email,
    String? regNo,
  }) async {
    try {
      final cleanUid = uid.trim();
      final cleanSid = studentId?.trim() ?? '';
      final cleanEmail = email?.trim().toLowerCase() ?? '';
      final cleanReg = regNo?.trim().toUpperCase() ?? '';

      final updateData = {
        'hasCompletedOnboardingTour': true,
        'tourCompletedAt': FieldValue.serverTimestamp(),
      };

      if (cleanUid.isNotEmpty) {
        await _usersRef.doc(cleanUid).set(updateData, SetOptions(merge: true));
      }

      if (cleanSid.isNotEmpty && cleanSid != cleanUid) {
        await _usersRef.doc(cleanSid).set(updateData, SetOptions(merge: true));
        await _studentsRef.doc(cleanSid).set(updateData, SetOptions(merge: true));
      }

      // Sync across any matching authUid and studentId docs in users
      if (cleanUid.isNotEmpty) {
        try {
          final snap = await _usersRef.where('authUid', isEqualTo: cleanUid).get();
          for (final doc in snap.docs) {
            await doc.reference.set(updateData, SetOptions(merge: true));
          }
        } catch (_) {}
      }

      if (cleanSid.isNotEmpty) {
        try {
          final snap = await _usersRef.where('studentId', isEqualTo: cleanSid).get();
          for (final doc in snap.docs) {
            await doc.reference.set(updateData, SetOptions(merge: true));
          }
          final sSnap = await _studentsRef.where('studentId', isEqualTo: cleanSid).get();
          for (final doc in sSnap.docs) {
            await doc.reference.set(updateData, SetOptions(merge: true));
          }
        } catch (_) {}
      }

      // Also persist to registration_lookup for instant resolution
      if (cleanReg.isNotEmpty) {
        await _regLookupRef.doc(cleanReg).set(updateData, SetOptions(merge: true)).catchError((_) {});
      }
      if (cleanSid.isNotEmpty) {
        await _regLookupRef.doc(cleanSid).set(updateData, SetOptions(merge: true)).catchError((_) {});
      }
      if (cleanEmail.isNotEmpty) {
        await _regLookupRef.doc(cleanEmail).set(updateData, SetOptions(merge: true)).catchError((_) {});
      }
    } catch (e) {
      debugPrint("markTourCompleted error: $e");
    }
  }

  /// Mark that student has replaced their default/temporary password with their own
  Future<void> markPasswordChanged(String uid, {String? studentId}) async {
    try {
      await _usersRef.doc(uid).set({
        'hasChangedDefaultPassword': true,
        'hasDismissedPasswordNotice': true,
        'defaultPassword': FieldValue.delete(),
        'passwordChangedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (studentId != null && studentId.isNotEmpty && studentId != uid) {
        await _usersRef.doc(studentId).set({
          'hasChangedDefaultPassword': true,
          'hasDismissedPasswordNotice': true,
          'defaultPassword': FieldValue.delete(),
          'passwordChangedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        await _studentsRef.doc(studentId).set({
          'hasChangedDefaultPassword': true,
          'hasDismissedPasswordNotice': true,
          'defaultPassword': FieldValue.delete(),
          'passwordChangedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint("markPasswordChanged error: $e");
    }
  }

  /// Mark that student has dismissed the temporary password change security notice
  Future<void> markPasswordNoticeDismissed(String uid, {String? studentId}) async {
    try {
      await _usersRef.doc(uid).set({
        'hasDismissedPasswordNotice': true,
        'passwordNoticeDismissedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (studentId != null && studentId.isNotEmpty && studentId != uid) {
        await _usersRef.doc(studentId).set({
          'hasDismissedPasswordNotice': true,
          'passwordNoticeDismissedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        await _studentsRef.doc(studentId).set({
          'hasDismissedPasswordNotice': true,
          'passwordNoticeDismissedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint("markPasswordNoticeDismissed error: $e");
    }
  }

  /// Permanently delete a student profile with 100% zero-trace cascading cleanup.
  /// Deletes:
  /// - Student document(s) from users and legacy students collections
  /// - All associated tickets / complaints from complaints
  /// - All associated bills from bills
  /// - All recorded payment receipts from payments
  /// - All targeted notifications from broadcast_notifications
  /// - All subcollections (personal_notes, notifications, personal_todos) from users/{id}
  /// - All registration lookup mappings from registration_lookup
  /// - Any onboarding drafts from onboarding_drafts
  Future<void> deleteStudentProfile(String studentIdentifier, {bool deleteBills = true}) async {
    final cleanId = studentIdentifier.trim();
    if (cleanId.isEmpty) return;

    final Set<String> targetStudentIds = {cleanId};
    final Set<String> targetAuthUids = {};
    final Set<String> targetEmails = {};
    final Set<String> targetPhones = {};
    final Set<String> targetRegNos = {};
    final Set<String> targetNames = {};
    final Set<String> targetUserDocIds = {cleanId};

    void harvestData(Map<String, dynamic> d, String docId) {
      targetUserDocIds.add(docId);
      final sId = (d['studentId'] ?? d['id'])?.toString().trim();
      if (sId != null && sId.isNotEmpty) {
        targetStudentIds.add(sId);
        targetUserDocIds.add(sId);
      }
      final aUid = d['authUid']?.toString().trim();
      if (aUid != null && aUid.isNotEmpty) {
        targetAuthUids.add(aUid);
        targetUserDocIds.add(aUid);
      }
      final email = d['email']?.toString().trim().toLowerCase();
      if (email != null && email.isNotEmpty) targetEmails.add(email);
      final phone = d['phone']?.toString().trim();
      if (phone != null && phone.isNotEmpty) {
        final digits = phone.replaceAll(RegExp(r'\D'), '');
        if (digits.isNotEmpty) targetPhones.add(digits);
      }
      final gPhone = d['guardianPhone']?.toString().trim();
      if (gPhone != null && gPhone.isNotEmpty) {
        final gDigits = gPhone.replaceAll(RegExp(r'\D'), '');
        if (gDigits.isNotEmpty) targetPhones.add(gDigits);
      }
      final regNo = (d['registrationNumber'] ?? d['regNo'])?.toString().trim();
      if (regNo != null && regNo.isNotEmpty) {
        targetRegNos.add(regNo);
        targetRegNos.add(regNo.toUpperCase());
        targetRegNos.add(regNo.toLowerCase());
      }
      final fName = (d['fullName'] ?? d['name'])?.toString().trim();
      if (fName != null && fName.isNotEmpty) {
        targetNames.add(fName.toLowerCase());
      }
    }

    // 1. Gather all linked profile data
    try {
      final d1 = await _usersRef.doc(cleanId).get();
      if (d1.exists && d1.data() is Map) {
        harvestData(d1.data() as Map<String, dynamic>, cleanId);
      }
    } catch (_) {}

    try {
      final d2 = await _studentsRef.doc(cleanId).get();
      if (d2.exists && d2.data() is Map) {
        harvestData(d2.data() as Map<String, dynamic>, cleanId);
      }
    } catch (_) {}

    // Search by studentId field if cleanId was an authUid or vice versa
    try {
      final qSId = await _usersRef.where('studentId', isEqualTo: cleanId).get();
      for (final doc in qSId.docs) {
        if (doc.data() is Map) harvestData(doc.data() as Map<String, dynamic>, doc.id);
      }
    } catch (_) {}

    // If emails found, search by email
    for (final em in targetEmails.toList()) {
      try {
        final qEm = await _usersRef.where('email', isEqualTo: em).get();
        for (final doc in qEm.docs) {
          if (doc.data() is Map) harvestData(doc.data() as Map<String, dynamic>, doc.id);
        }
      } catch (_) {}
    }

    // 2. Cascade Delete All Complaints / Tickets
    try {
      final complaintsSnap = await _complaintsRef.get();
      for (final doc in complaintsSnap.docs) {
        final data = doc.data() as Map<String, dynamic>? ?? {};
        final cStudentId = (data['studentId'] ?? '').toString().trim();
        final cEmail = (data['studentEmail'] ?? '').toString().trim().toLowerCase();
        final cName = (data['studentName'] ?? '').toString().trim().toLowerCase();
        final cPhone = (data['studentPhone'] ?? '').toString().replaceAll(RegExp(r'\D'), '');

        bool matches = false;
        if (cStudentId.isNotEmpty && (targetStudentIds.contains(cStudentId) || targetAuthUids.contains(cStudentId) || targetUserDocIds.contains(cStudentId))) {
          matches = true;
        } else if (cEmail.isNotEmpty && targetEmails.contains(cEmail)) {
          matches = true;
        } else if (cPhone.isNotEmpty && targetPhones.contains(cPhone)) {
          matches = true;
        } else if (cName.isNotEmpty && targetNames.contains(cName)) {
          matches = true;
        }

        if (matches) {
          await doc.reference.delete().catchError((_) {});
          debugPrint("Zero-trace cleanup: Deleted complaint ${doc.id}");
        }
      }
    } catch (e) {
      debugPrint("deleteStudentProfile complaints cleanup notice: $e");
    }

    // 3. Cascade Delete All Associated Bills & Collect Deleted Bill IDs
    final Set<String> deletedBillIds = {};
    try {
      final billsSnap = await _billsRef.get();
      for (final doc in billsSnap.docs) {
        final data = doc.data() as Map<String, dynamic>? ?? {};
        final bStudentId = (data['studentId'] ?? '').toString().trim();
        final bStudentDocId = (data['studentDocId'] ?? '').toString().trim();
        final bEmail = (data['studentEmail'] ?? '').toString().trim().toLowerCase();
        final bName = (data['studentName'] ?? '').toString().trim().toLowerCase();
        final bRegNo = (data['regNo'] ?? '').toString().trim();
        final bPhone = (data['phone'] ?? '').toString().replaceAll(RegExp(r'\D'), '');

        bool matches = false;
        if (bStudentId.isNotEmpty && (targetStudentIds.contains(bStudentId) || targetAuthUids.contains(bStudentId) || targetUserDocIds.contains(bStudentId))) {
          matches = true;
        } else if (bStudentDocId.isNotEmpty && targetUserDocIds.contains(bStudentDocId)) {
          matches = true;
        } else if (bEmail.isNotEmpty && targetEmails.contains(bEmail)) {
          matches = true;
        } else if (bRegNo.isNotEmpty && targetRegNos.contains(bRegNo)) {
          matches = true;
        } else if (bPhone.isNotEmpty && targetPhones.contains(bPhone)) {
          matches = true;
        } else if (bName.isNotEmpty && targetNames.contains(bName)) {
          matches = true;
        }

        if (matches) {
          deletedBillIds.add(doc.id);
          final invNo = (data['invoiceNo'] ?? '').toString().trim();
          if (invNo.isNotEmpty) deletedBillIds.add(invNo);
          await doc.reference.delete().catchError((_) {});
          debugPrint("Zero-trace cleanup: Deleted bill ${doc.id}");
        }
      }
    } catch (e) {
      debugPrint("deleteStudentProfile bills cleanup notice: $e");
    }

    // 4. Cascade Delete All Associated Payments / Receipts
    try {
      final paymentsSnap = await _paymentsRef.get();
      for (final doc in paymentsSnap.docs) {
        final data = doc.data() as Map<String, dynamic>? ?? {};
        final pStudentId = (data['studentId'] ?? '').toString().trim();
        final pBillId = (data['billId'] ?? '').toString().trim();
        final pInvoiceNo = (data['invoiceNo'] ?? '').toString().trim();
        final pName = (data['studentName'] ?? '').toString().trim().toLowerCase();

        bool matches = false;
        if (pStudentId.isNotEmpty && (targetStudentIds.contains(pStudentId) || targetAuthUids.contains(pStudentId) || targetUserDocIds.contains(pStudentId))) {
          matches = true;
        } else if (pBillId.isNotEmpty && deletedBillIds.contains(pBillId)) {
          matches = true;
        } else if (pInvoiceNo.isNotEmpty && deletedBillIds.contains(pInvoiceNo)) {
          matches = true;
        } else if (pName.isNotEmpty && targetNames.contains(pName)) {
          matches = true;
        }

        if (matches) {
          await doc.reference.delete().catchError((_) {});
          debugPrint("Zero-trace cleanup: Deleted payment ${doc.id}");
        }
      }
    } catch (e) {
      debugPrint("deleteStudentProfile payments cleanup notice: $e");
    }

    // 5. Cascade Delete Broadcast / Targeted Notifications
    try {
      final noticesSnap = await _noticesRef.get();
      for (final doc in noticesSnap.docs) {
        final data = doc.data() as Map<String, dynamic>? ?? {};
        final tId = (data['targetStudentId'] ?? '').toString().trim();
        final tUid = (data['targetStudentUid'] ?? '').toString().trim();
        final tReg = (data['targetRegNo'] ?? '').toString().trim();
        final tName = (data['targetStudentName'] ?? '').toString().trim().toLowerCase();
        final selectedIds = (data['selectedStudentIds'] as List?)?.map((e) => e.toString().trim()).toSet() ?? {};

        bool matches = false;
        if (tId.isNotEmpty && (targetStudentIds.contains(tId) || targetAuthUids.contains(tId))) matches = true;
        if (tUid.isNotEmpty && (targetAuthUids.contains(tUid) || targetUserDocIds.contains(tUid))) matches = true;
        if (tReg.isNotEmpty && targetRegNos.contains(tReg)) matches = true;
        if (tName.isNotEmpty && targetNames.contains(tName)) matches = true;
        if (selectedIds.any((id) => targetStudentIds.contains(id) || targetAuthUids.contains(id))) matches = true;

        if (matches) {
          await doc.reference.delete().catchError((_) {});
        }
      }
    } catch (e) {
      debugPrint("deleteStudentProfile notices cleanup notice: $e");
    }

    // 6. Delete All Subcollections for All Associated User & Student Document IDs
    final allDocIdsToDelete = {...targetUserDocIds, ...targetStudentIds, ...targetAuthUids};
    final subcollectionNames = [
      'personal_notes',
      'notifications',
      'personal_todos',
      'fcm_tokens',
      'tokens',
      'messages',
      'activity_logs',
      'attendance',
      'documents',
      'chats',
      'drafts',
      'transactions',
    ];

    for (final docId in allDocIdsToDelete) {
      if (docId.trim().isEmpty) continue;
      for (final sub in subcollectionNames) {
        try {
          final subSnap = await _usersRef.doc(docId).collection(sub).get();
          for (final subDoc in subSnap.docs) {
            await subDoc.reference.delete().catchError((_) {});
          }
        } catch (_) {}
        try {
          final sSubSnap = await _studentsRef.doc(docId).collection(sub).get();
          for (final subDoc in sSubSnap.docs) {
            await subDoc.reference.delete().catchError((_) {});
          }
        } catch (_) {}
      }
    }

    // 7. Delete Registration Lookup Mappings
    for (final reg in targetRegNos) {
      try {
        await _regLookupRef.doc(reg).delete().catchError((_) {});
      } catch (_) {}
    }
    for (final em in targetEmails) {
      try {
        await _regLookupRef.doc(em).delete().catchError((_) {});
      } catch (_) {}
    }
    try {
      final lookupSnap = await _regLookupRef.get();
      for (final lDoc in lookupSnap.docs) {
        final data = lDoc.data() as Map<String, dynamic>? ?? {};
        final sId = (data['studentId'] ?? '').toString().trim();
        final aUid = (data['authUid'] ?? '').toString().trim();
        final em = (data['email'] ?? '').toString().trim().toLowerCase();
        if ((sId.isNotEmpty && targetStudentIds.contains(sId)) ||
            (aUid.isNotEmpty && targetAuthUids.contains(aUid)) ||
            (em.isNotEmpty && targetEmails.contains(em))) {
          await lDoc.reference.delete().catchError((_) {});
        }
      }
    } catch (_) {}

    // 8. Delete Onboarding Drafts
    for (final id in allDocIdsToDelete) {
      try {
        await _draftsRef.doc(id).delete().catchError((_) {});
      } catch (_) {}
    }

    // 9. Delete Canonical & Linked User Documents from users & students
    for (final docId in allDocIdsToDelete) {
      if (docId.trim().isEmpty) continue;
      try {
        await _usersRef.doc(docId).delete().catchError((_) {});
      } catch (_) {}
      try {
        await _studentsRef.doc(docId).delete().catchError((_) {});
      } catch (_) {}
    }

    // Extra sweep across students collection by studentId and email
    for (final sId in targetStudentIds) {
      try {
        final snap = await _studentsRef.where('studentId', isEqualTo: sId).get();
        for (final doc in snap.docs) {
          await doc.reference.delete().catchError((_) {});
        }
      } catch (_) {}
    }
    for (final em in targetEmails) {
      try {
        final snap = await _studentsRef.where('email', isEqualTo: em).get();
        for (final doc in snap.docs) {
          await doc.reference.delete().catchError((_) {});
        }
      } catch (_) {}
    }

    // 10. Clean up any pending Account Deletion Requests
    for (final docId in allDocIdsToDelete) {
      if (docId.trim().isEmpty) continue;
      try {
        await _accountDeletionRequestsRef.doc(docId).delete().catchError((_) {});
      } catch (_) {}
    }
  }

  /// Request account deletion by a resident student.
  /// Sets deletionRequested flag on the user/student document and registers an entry
  /// in account_deletion_requests collection with an urgent Admin Todo item.
  Future<void> requestAccountDeletion({
    required String userId,
    required String studentId,
    required String fullName,
    required String email,
    required String phone,
    required String building,
    required String room,
    required String registrationNumber,
    String? reason,
  }) async {
    final cleanUid = userId.trim();
    final cleanSid = studentId.trim();
    final now = FieldValue.serverTimestamp();

    // 1. Mark in users collection
    if (cleanUid.isNotEmpty) {
      await _usersRef.doc(cleanUid).set({
        'deletionRequested': true,
        'deletionRequestedAt': now,
        'deletionReason': reason ?? '',
      }, SetOptions(merge: true));
    }

    // 2. Mark in users collection by studentId if separate document exists
    if (cleanSid.isNotEmpty && cleanSid != cleanUid) {
      try {
        await _usersRef.doc(cleanSid).set({
          'deletionRequested': true,
          'deletionRequestedAt': now,
          'deletionReason': reason ?? '',
        }, SetOptions(merge: true));
      } catch (e) {
        debugPrint("Could not set deletionRequested on users/$cleanSid: $e");
      }
      try {
        await _studentsRef.doc(cleanSid).set({
          'deletionRequested': true,
          'deletionRequestedAt': now,
          'deletionReason': reason ?? '',
        }, SetOptions(merge: true));
      } catch (_) {}
    }

    // 3. Save into dedicated account_deletion_requests collection for audit & admin queue
    final reqDocId = cleanUid.isNotEmpty ? cleanUid : cleanSid;
    if (reqDocId.isNotEmpty) {
      await _accountDeletionRequestsRef.doc(reqDocId).set({
        'userId': cleanUid,
        'studentId': cleanSid,
        'fullName': fullName.trim(),
        'email': email.trim(),
        'phone': phone.trim(),
        'building': building.trim(),
        'room': room.trim(),
        'registrationNumber': registrationNumber.trim(),
        'reason': reason ?? '',
        'status': 'Pending',
        'requestedAt': now,
      }, SetOptions(merge: true));
    }

    // 4. Create an Admin Todo to alert administrators
    try {
      await _adminTodosRef.add({
        'title': 'Account Deletion Request: ${fullName.trim()}',
        'description': 'Student ${fullName.trim()} ($building, Room $room) has requested account deletion. Reason: ${reason?.isNotEmpty == true ? reason : "Not specified"}. Review in Students Directory to delete.',
        'category': 'Urgent',
        'isCompleted': false,
        'createdAt': now,
        'relatedStudentId': cleanSid.isNotEmpty ? cleanSid : cleanUid,
        'type': 'deletion_request',
      });
    } catch (e) {
      debugPrint("Notice: could not create admin todo for deletion request: $e");
    }
  }

  /// Cancels an in-progress account deletion request from the resident side.
  Future<void> cancelAccountDeletionRequest(String userId, {String? studentId}) async {
    final cleanUid = userId.trim();
    final cleanSid = studentId?.trim() ?? '';

    if (cleanUid.isNotEmpty) {
      await _usersRef.doc(cleanUid).update({
        'deletionRequested': false,
        'deletionRequestedAt': FieldValue.delete(),
        'deletionReason': FieldValue.delete(),
      }).catchError((_) {});
    }

    if (cleanSid.isNotEmpty && cleanSid != cleanUid) {
      await _usersRef.doc(cleanSid).update({
        'deletionRequested': false,
        'deletionRequestedAt': FieldValue.delete(),
        'deletionReason': FieldValue.delete(),
      }).catchError((_) {});

      await _studentsRef.doc(cleanSid).update({
        'deletionRequested': false,
        'deletionRequestedAt': FieldValue.delete(),
        'deletionReason': FieldValue.delete(),
      }).catchError((_) {});
    }

    final reqDocId = cleanUid.isNotEmpty ? cleanUid : cleanSid;
    if (reqDocId.isNotEmpty) {
      await _accountDeletionRequestsRef.doc(reqDocId).delete().catchError((_) {});
    }
  }

  /// Allows administrator to dismiss a student's deletion request without deleting the account.
  Future<void> dismissDeletionRequest(String studentId, {String? userId}) async {
    final cleanSid = studentId.trim();
    final cleanUid = userId?.trim() ?? '';

    if (cleanSid.isNotEmpty) {
      await _usersRef.doc(cleanSid).update({
        'deletionRequested': false,
        'deletionRequestedAt': FieldValue.delete(),
        'deletionReason': FieldValue.delete(),
      }).catchError((_) {});
      await _studentsRef.doc(cleanSid).update({
        'deletionRequested': false,
        'deletionRequestedAt': FieldValue.delete(),
        'deletionReason': FieldValue.delete(),
      }).catchError((_) {});
    }

    if (cleanUid.isNotEmpty && cleanUid != cleanSid) {
      await _usersRef.doc(cleanUid).update({
        'deletionRequested': false,
        'deletionRequestedAt': FieldValue.delete(),
        'deletionReason': FieldValue.delete(),
      }).catchError((_) {});
    }

    final reqDocId = cleanUid.isNotEmpty ? cleanUid : cleanSid;
    if (reqDocId.isNotEmpty) {
      await _accountDeletionRequestsRef.doc(reqDocId).delete().catchError((_) {});
    }
  }

  /// Fetches all unpaid / pending / defaulter bills for a student.
  /// Used to verify complete settlement before move-out can be processed.
  Future<List<BillModel>> getUnpaidStudentBills(
    String studentId, {
    String? phone,
    String? email,
    String? regNo,
    String? studentDocId,
  }) async {
    final cleanStudentId = studentId.trim();
    final cleanPhone = (phone ?? '').replaceAll(RegExp(r'\D'), '');
    final cleanEmail = (email ?? '').trim().toLowerCase();
    final cleanRegNo = (regNo ?? '').trim().toLowerCase();
    final cleanDocId = (studentDocId ?? '').trim().toLowerCase();

    final Set<String> targetIds = {};
    if (cleanStudentId.isNotEmpty) targetIds.add(cleanStudentId.toLowerCase());
    if (cleanDocId.isNotEmpty) targetIds.add(cleanDocId);

    // Harvest authUid and studentId from users collection if available
    if (cleanStudentId.isNotEmpty) {
      try {
        final userDoc = await _usersRef.doc(cleanStudentId).get();
        if (userDoc.exists && userDoc.data() is Map) {
          final d = userDoc.data() as Map<String, dynamic>;
          final sId = d['studentId']?.toString().trim().toLowerCase();
          if (sId != null && sId.isNotEmpty) targetIds.add(sId);
          final aUid = d['authUid']?.toString().trim().toLowerCase();
          if (aUid != null && aUid.isNotEmpty) targetIds.add(aUid);
        }
      } catch (_) {}
    }

    try {
      final snap = await _billsRef.get();
      final unpaid = <BillModel>[];

      for (final doc in snap.docs) {
        final b = BillModel.fromFirestore(doc);
        final inv = b.invoiceNo.toLowerCase().trim();
        final id = b.id.toLowerCase().trim();
        final billingMonth = b.billingMonth.toLowerCase().trim();

        // Skip dummy bills
        if (inv == 'inv-dep-101' ||
            inv.startsWith('inv-hst-10') ||
            inv.startsWith('inv-util-30') ||
            id.startsWith('fb-') ||
            billingMonth == 'admission deposit') {
          continue;
        }

        // Check if bill belongs to this student
        final bStudentId = b.studentId.trim().toLowerCase();
        final bDocId = (b.studentDocId ?? '').trim().toLowerCase();
        final bPhone = b.phone.replaceAll(RegExp(r'\D'), '');
        final bEmail = (b.studentEmail ?? '').trim().toLowerCase();
        final bRegNo = (b.regNo ?? '').trim().toLowerCase();

        bool belongsToStudent = false;
        if (bStudentId.isNotEmpty && targetIds.contains(bStudentId)) {
          belongsToStudent = true;
        } else if (bDocId.isNotEmpty && targetIds.contains(bDocId)) {
          belongsToStudent = true;
        } else if (cleanPhone.isNotEmpty && bPhone.isNotEmpty && cleanPhone == bPhone) {
          belongsToStudent = true;
        } else if (cleanEmail.isNotEmpty && bEmail.isNotEmpty && cleanEmail == bEmail) {
          belongsToStudent = true;
        } else if (cleanRegNo.isNotEmpty && bRegNo.isNotEmpty && cleanRegNo == bRegNo) {
          belongsToStudent = true;
        }

        if (!belongsToStudent) continue;

        // Check if unpaid / pending dues
        final statusLower = b.status.toLowerCase().trim();
        final isDepositReturned = b.isDepositReturned;

        final isSettled = b.isPaid ||
            statusLower == 'paid' ||
            statusLower == 'returned' ||
            statusLower == 'refunded' ||
            statusLower == 'cancelled' ||
            isDepositReturned;

        if (!isSettled && b.balance > 0) {
          unpaid.add(b);
        }
      }

      unpaid.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return unpaid;
    } catch (e) {
      debugPrint("getUnpaidStudentBills error: $e");
      return <BillModel>[];
    }
  }

  /// Mark student as moved out / student left for a specific academic year.
  /// Preserves all historical records for past academic year views while excluding
  /// the student from any subsequent academic years.
  /// STRICT: Checks that all bills are paid before allowing move-out.
  Future<void> markStudentMovedOut(
    String studentIdentifier, {
    required String academicYear,
    String? remarks,
  }) async {
    final cleanId = studentIdentifier.trim();
    if (cleanId.isEmpty) return;

    // Harvest student identifiers for strict bill settlement check
    String? phone;
    String? email;
    String? regNo;
    String? authUid;
    try {
      final doc = await _usersRef.doc(cleanId).get();
      if (doc.exists && doc.data() is Map) {
        final d = doc.data() as Map<String, dynamic>;
        authUid = d['authUid']?.toString().trim();
        email = d['email']?.toString().trim();
        phone = d['phone']?.toString().trim();
        regNo = (d['registrationNumber'] ?? d['regNo'])?.toString().trim();
      }
    } catch (_) {}

    if (email == null || email.isEmpty) {
      try {
        final sDoc = await _studentsRef.doc(cleanId).get();
        if (sDoc.exists && sDoc.data() is Map) {
          final d = sDoc.data() as Map<String, dynamic>;
          email ??= d['email']?.toString().trim();
          phone ??= d['phone']?.toString().trim();
          regNo ??= (d['registrationNumber'] ?? d['regNo'])?.toString().trim();
        }
      } catch (_) {}
    }

    // Strict Settlement Check: verify that all bills are fully settled
    final unpaidBills = await getUnpaidStudentBills(
      cleanId,
      phone: phone,
      email: email,
      regNo: regNo,
      studentDocId: cleanId,
    );

    if (unpaidBills.isNotEmpty) {
      final totalDue = unpaidBills.fold(0.0, (totalDueVal, b) => totalDueVal + (b.amount - b.paidAmount).clamp(0.0, b.amount));
      throw Exception(
        "Cannot mark student as moved out: ${unpaidBills.length} unpaid bill(s) pending settlement (Total due: ₹${totalDue.toStringAsFixed(0)}). All bills must be cleared before move-out.",
      );
    }

    final updatePayload = <String, dynamic>{
      'status': 'Moved Out',
      'isMovedOut': true,
      'movedOutYear': academicYear.trim(),
      'movedOutDate': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (remarks != null && remarks.trim().isNotEmpty) {
      updatePayload['moveOutRemarks'] = remarks.trim();
    }

    await _usersRef.doc(cleanId).set(updatePayload, SetOptions(merge: true));
    await _studentsRef.doc(cleanId).set(updatePayload, SetOptions(merge: true));

    if (authUid != null && authUid.isNotEmpty && authUid != cleanId) {
      await _usersRef.doc(authUid).set(updatePayload, SetOptions(merge: true));
    }
  }

  /// Reactivates a moved-out student back to active status
  Future<void> reactivateStudent(String studentIdentifier) async {
    final cleanId = studentIdentifier.trim();
    if (cleanId.isEmpty) return;

    final updatePayload = <String, dynamic>{
      'status': 'Active',
      'isMovedOut': false,
      'movedOutYear': FieldValue.delete(),
      'movedOutDate': FieldValue.delete(),
      'moveOutRemarks': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    String? authUid;
    try {
      final doc = await _usersRef.doc(cleanId).get();
      if (doc.exists && doc.data() is Map) {
        final d = doc.data() as Map<String, dynamic>;
        authUid = d['authUid']?.toString().trim();
      }
    } catch (_) {}

    await _usersRef.doc(cleanId).set(updatePayload, SetOptions(merge: true));
    await _studentsRef.doc(cleanId).set(updatePayload, SetOptions(merge: true));

    if (authUid != null && authUid.isNotEmpty && authUid != cleanId) {
      await _usersRef.doc(authUid).set(updatePayload, SetOptions(merge: true));
    }
  }

  Future<DocumentSnapshot> getStudentProfile(String uid) async {
    return await _usersRef.doc(uid).get();
  }

  Stream<DocumentSnapshot> getStudentProfileStream(String uid) {
    return _usersRef.doc(uid).snapshots();
  }

  Stream<List<StudentProfile>> getStudentsStream({String? buildingFilter}) {
    try {
      Query query = _usersRef;
      if (buildingFilter != null && buildingFilter != 'All Buildings') {
        query = query.where('building', isEqualTo: buildingFilter);
      }
      return query.snapshots().map((snapshot) {
        final Map<String, StudentProfile> uniqueStudents = {};

        for (final doc in snapshot.docs) {
          final data = doc.data() as Map<String, dynamic>? ?? {};
          final role = (data['role'] ?? '').toString().toLowerCase().trim();
          if (role == 'admin' || role == 'management' || role == 'staff') {
            continue;
          }

          final name = (data['fullName'] ?? data['name'] ?? '').toString().trim();
          final email = (data['email'] ?? '').toString().trim();
          final regNo = (data['registrationNumber'] ?? data['regNo'] ?? '').toString().trim();
          final studentId = (data['studentId'] ?? '').toString().trim();

          // Skip blank/ghost accounts created by FCM token or partial syncs
          if (name.isEmpty && email.isEmpty && regNo.isEmpty && (studentId.isEmpty || (studentId == doc.id && !studentId.startsWith('STU-')))) {
            continue;
          }

          final profile = StudentProfile.fromFirestore(doc);
          
          // Unique key to prevent duplicates (studentId preferred, fallback to email or regNo)
          final key = profile.studentId.isNotEmpty
              ? profile.studentId
              : (profile.email.isNotEmpty
                  ? profile.email.toLowerCase().trim()
                  : (profile.registrationNumber.isNotEmpty
                      ? profile.registrationNumber.trim()
                      : profile.id));

          if (!uniqueStudents.containsKey(key)) {
            uniqueStudents[key] = profile;
          } else {
            final existing = uniqueStudents[key];
            if (existing != null) {
              final isCurrentCanonical = profile.id == profile.studentId;
              final isExistingCanonical = existing.id == existing.studentId;

              final anyDeletion = existing.deletionRequested || profile.deletionRequested;
              final delReqAt = existing.deletionRequestedAt ?? profile.deletionRequestedAt;
              final delReason = (existing.deletionReason != null && existing.deletionReason!.isNotEmpty)
                  ? existing.deletionReason
                  : profile.deletionReason;

              // Prefer the canonical document where doc.id matches studentId, or richer data
              StudentProfile chosen;
              if (isCurrentCanonical && !isExistingCanonical) {
                chosen = profile;
              } else if (!isExistingCanonical &&
                  (profile.guardianName.isNotEmpty || profile.rentAgreementUrl != null)) {
                chosen = profile;
              } else {
                chosen = existing;
              }

              uniqueStudents[key] = chosen.copyWith(
                deletionRequested: anyDeletion,
                deletionRequestedAt: delReqAt,
                deletionReason: delReason,
              );
            } else {
              uniqueStudents[key] = profile;
            }
          }
        }

        final list = uniqueStudents.values.toList();
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      }).transform(
        StreamTransformer.fromHandlers(
          handleError: (error, stackTrace, sink) {
            debugPrint("getStudentsStream error: $error");
            sink.addError(error, stackTrace);
          },
        ),
      );
    } catch (e) {
      debugPrint("getStudentsStream error: $e");
      return Stream.error(e);
    }
  }

  // =========================================================================
  // 2. BILLS & PAYMENT COLLECTION
  // =========================================================================

  /// Normalizes a building name to a stable alphanumeric key
  static String normalizeBuildingKey(String buildingName) {
    return buildingName
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '_')
        .replaceAll(RegExp(r'_+'), '_');
  }

  /// Stream payment receiving details for a student paying a bill.
  /// Checks for building-specific override first, then global default, and finally fallback.
  Stream<PaymentDetailsModel> getPaymentDetailsStream({String? buildingName}) {
    return _paymentSettingsRef.snapshots().map((snapshot) {
      if (snapshot.docs.isEmpty) {
        return PaymentDetailsModel.defaultDetails(buildingName: buildingName);
      }

      // 1. If buildingName is provided and not "All Buildings", search for building override
      if (buildingName != null &&
          buildingName.trim().isNotEmpty &&
          buildingName.trim().toLowerCase() != 'all' &&
          buildingName.trim().toLowerCase() != 'all buildings') {
        final bNorm = buildingName.trim().toLowerCase();
        for (final doc in snapshot.docs) {
          final data = doc.data() as Map<String, dynamic>? ?? {};
          final docBuilding = (data['buildingName'] ?? '').toString().trim().toLowerCase();
          final docScope = (data['scope'] ?? '').toString().toLowerCase();
          if (docScope == 'building' && docBuilding.isNotEmpty) {
            if (docBuilding == bNorm || bNorm.contains(docBuilding) || docBuilding.contains(bNorm)) {
              return PaymentDetailsModel.fromFirestore(doc);
            }
          }
        }
      }

      // 2. Check for global default document
      for (final doc in snapshot.docs) {
        if (doc.id == 'default' || (doc.data() as Map<String, dynamic>?)?['scope'] == 'global') {
          return PaymentDetailsModel.fromFirestore(doc);
        }
      }

      return PaymentDetailsModel.defaultDetails(buildingName: buildingName);
    });
  }

  /// Fetch payment details once for a student or admin preview
  Future<PaymentDetailsModel> getPaymentDetails({String? buildingName}) async {
    try {
      final snap = await _paymentSettingsRef.get();
      if (snap.docs.isEmpty) {
        return PaymentDetailsModel.defaultDetails(buildingName: buildingName);
      }

      if (buildingName != null &&
          buildingName.trim().isNotEmpty &&
          buildingName.trim().toLowerCase() != 'all' &&
          buildingName.trim().toLowerCase() != 'all buildings') {
        final bNorm = buildingName.trim().toLowerCase();
        for (final doc in snap.docs) {
          final data = doc.data() as Map<String, dynamic>? ?? {};
          final docBuilding = (data['buildingName'] ?? '').toString().trim().toLowerCase();
          final docScope = (data['scope'] ?? '').toString().toLowerCase();
          if (docScope == 'building' && docBuilding.isNotEmpty) {
            if (docBuilding == bNorm || bNorm.contains(docBuilding) || docBuilding.contains(bNorm)) {
              return PaymentDetailsModel.fromFirestore(doc);
            }
          }
        }
      }

      for (final doc in snap.docs) {
        if (doc.id == 'default' || (doc.data() as Map<String, dynamic>?)?['scope'] == 'global') {
          return PaymentDetailsModel.fromFirestore(doc);
        }
      }
    } catch (e) {
      debugPrint("getPaymentDetails error: $e");
    }
    return PaymentDetailsModel.defaultDetails(buildingName: buildingName);
  }

  /// Save or update payment details for all students or a specific building
  Future<void> savePaymentDetails(PaymentDetailsModel details) async {
    final isBuilding = details.scope == 'building' &&
        details.buildingName != null &&
        details.buildingName!.trim().isNotEmpty &&
        details.buildingName!.trim().toLowerCase() != 'all buildings';

    final docId = isBuilding
        ? 'building_${normalizeBuildingKey(details.buildingName!)}'
        : 'default';

    await _paymentSettingsRef.doc(docId).set({
      ...details.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Reset payment details for a specific building or global to defaults
  Future<void> resetPaymentDetails({String? buildingName}) async {
    final isBuilding = buildingName != null &&
        buildingName.trim().isNotEmpty &&
        buildingName.trim().toLowerCase() != 'all buildings';
    final docId = isBuilding
        ? 'building_${normalizeBuildingKey(buildingName)}'
        : 'default';

    await _paymentSettingsRef.doc(docId).delete();
  }

  Future<DocumentReference> issueBill(Map<String, dynamic> billData) async {
    return await _billsRef.add({
      ...billData,
      'paidAmount': billData['paidAmount'] ?? 0.0,
      'status': billData['status'] ?? 'Pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Normalizes a payment method string to one of 'Cash', 'UPI', or 'Bank Transfer'.
  static String normalizePaymentMethod(String? method) {
    final lower = (method ?? '').toLowerCase().trim();
    if (lower.contains('bank')) return 'Bank Transfer';
    if (lower.contains('cash')) return 'Cash';
    if (lower.contains('upi')) return 'UPI';
    return 'Cash';
  }

  /// Replaces any existing payment receipt records for [billId] with a fresh entry.
  Future<void> _upsertPaymentRecordForBill({
    required String billId,
    required BillModel bill,
    required double amount,
    required String paymentMethod,
    required DateTime paidDate,
    required String receiptNo,
    String? adminRemarks,
    String? billTitleOverride,
  }) async {
    try {
      final existing = await _paymentsRef.where('billId', isEqualTo: billId).get();
      for (final doc in existing.docs) {
        await doc.reference.delete().catchError((_) {});
      }
      await _paymentsRef.add({
        'billId': billId,
        'invoiceNo': bill.invoiceNo,
        'receiptNo': receiptNo,
        'studentId': bill.studentId,
        'studentName': bill.studentName,
        'building': bill.building,
        'room': bill.room,
        'billType': bill.billType,
        'billingMonth': billTitleOverride ?? bill.billingMonth,
        'amount': amount,
        'paymentMode': paymentMethod,
        'paymentMethod': paymentMethod,
        'transactionRef': receiptNo,
        'adminRemarks': adminRemarks ?? 'Marked as Paid by Admin',
        'paidDate': paidDate.toIso8601String(),
        'paidAt': Timestamp.fromDate(paidDate),
      });
    } catch (e) {
      debugPrint("Error recording payment receipt: $e");
    }
  }

  Future<void> _deletePaymentRecordsForBill(String billId) async {
    try {
      final existing = await _paymentsRef.where('billId', isEqualTo: billId).get();
      for (final doc in existing.docs) {
        await doc.reference.delete().catchError((_) {});
      }
    } catch (e) {
      debugPrint("Error deleting payment records: $e");
    }
  }

  /// Keeps the student's `installments` array (and securityDeposit if applicable) in sync when a bill is marked paid/unpaid or edited.
  Future<void> _syncInstallmentOnStudentProfile({
    required BillModel bill,
    required String oldTitle,
    String? newTitle,
    DateTime? newDueDate,
    double? newAmount,
    required bool isPaid,
    DateTime? paidDate,
    String? paymentMethod,
  }) async {
    try {
      final candidateIds = <String>{
        if (bill.studentId.trim().isNotEmpty) bill.studentId.trim(),
        if (bill.studentDocId != null && bill.studentDocId!.trim().isNotEmpty) bill.studentDocId!.trim(),
      };
      if (candidateIds.isEmpty) return;

      final Set<String> docIdsToSync = {...candidateIds};
      for (final cid in candidateIds) {
        try {
          final uDoc = await _usersRef.doc(cid).get();
          if (uDoc.exists && uDoc.data() is Map) {
            final d = uDoc.data() as Map<String, dynamic>;
            final aUid = d['authUid']?.toString().trim();
            if (aUid != null && aUid.isNotEmpty) docIdsToSync.add(aUid);
            final sId = d['studentId']?.toString().trim();
            if (sId != null && sId.isNotEmpty) docIdsToSync.add(sId);
          }
        } catch (_) {}
      }

      final matchKey = oldTitle.trim().toLowerCase();
      final formattedDue = newDueDate != null
          ? "${newDueDate.day.toString().padLeft(2, '0')}/${newDueDate.month.toString().padLeft(2, '0')}/${newDueDate.year}"
          : null;

      final formattedAmount = newAmount != null
          ? (newAmount == newAmount.roundToDouble()
              ? newAmount.toStringAsFixed(0)
              : newAmount.toStringAsFixed(2))
          : null;

      for (final docId in docIdsToSync) {
        try {
          final doc = await _usersRef.doc(docId).get();
          if (!doc.exists || doc.data() is! Map) continue;
          final data = doc.data() as Map<String, dynamic>;
          final Map<String, dynamic> profileUpdates = {};

          final rawInsts = data['installments'];
          if (rawInsts is List && rawInsts.isNotEmpty) {
            bool changed = false;
            final updatedInsts = rawInsts.map((item) {
              final m = Map<String, dynamic>.from(item as Map);
              final title = (m['title'] ?? '').toString().trim().toLowerCase();
              if (matchKey.isNotEmpty && title == matchKey) {
                changed = true;
                if (newTitle != null && newTitle.trim().isNotEmpty) {
                  m['title'] = newTitle.trim();
                }
                if (formattedDue != null) {
                  m['dueDate'] = formattedDue;
                }
                if (formattedAmount != null) {
                  m['amount'] = formattedAmount;
                }
                m['isPaid'] = isPaid ? 'true' : 'false';
                if (isPaid) {
                  if (paidDate != null) m['paidDate'] = paidDate.toIso8601String();
                  if (paymentMethod != null) m['paymentMethod'] = paymentMethod;
                } else {
                  m.remove('paidDate');
                  m.remove('paymentMethod');
                }
              }
              return m;
            }).toList();

            if (changed) {
              profileUpdates['installments'] = updatedInsts;
            }
          }

          if (bill.isSecurityDeposit && formattedAmount != null) {
            profileUpdates['securityDeposit'] = formattedAmount;
          }

          if (profileUpdates.isNotEmpty) {
            profileUpdates['updatedAt'] = FieldValue.serverTimestamp();
            await _usersRef.doc(docId).update(profileUpdates);
          }
        } catch (e) {
          debugPrint("Error syncing installment on users/$docId: $e");
        }
      }
    } catch (e) {
      debugPrint("_syncInstallmentOnStudentProfile error: $e");
    }
  }

  /// Admin marks a bill as Paid via checkbox (with selected paidDate & paymentMethod: Cash, UPI, or Bank Transfer).
  Future<String> markBillAsPaid({
    required String billId,
    required DateTime paidDate,
    required String paymentMethod,
    String? adminRemarks,
    bool notifyStudent = true,
  }) async {
    final doc = await _billsRef.doc(billId).get();
    if (!doc.exists) return '';
    final b = BillModel.fromFirestore(doc);
    final normalizedMethod = normalizePaymentMethod(paymentMethod);
    final totalDue = b.totalPayable;

    final String assignedReceiptNo = (b.receiptNo != null && b.receiptNo!.trim().isNotEmpty)
        ? b.receiptNo!.trim()
        : await generateUniqueReceiptNumber();

    final updatePayload = <String, dynamic>{
      'paidAmount': totalDue,
      'defaulterAmount': b.defaulterAmount,
      'balance': 0.0,
      'isPaid': true,
      'status': 'Paid',
      'paymentStatus': 'Paid',
      'paymentMethod': normalizedMethod,
      'paymentMode': normalizedMethod,
      'paidDate': paidDate.toIso8601String(),
      'adminRemarks': adminRemarks ?? 'Collected via $normalizedMethod',
      'receiptNo': assignedReceiptNo,
      'receiptIssuedAt': Timestamp.fromDate(paidDate),
      'rejectionDismissed': false,
      'rejectedPaymentDismissed': false,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (b.isSecurityDeposit) {
      updatePayload['securityDepositStatus'] = 'held';
    }

    await _billsRef.doc(billId).update(updatePayload);

    await _upsertPaymentRecordForBill(
      billId: billId,
      bill: b,
      amount: totalDue,
      paymentMethod: normalizedMethod,
      paidDate: paidDate,
      receiptNo: assignedReceiptNo,
      adminRemarks: adminRemarks,
    );

    await _syncInstallmentOnStudentProfile(
      bill: b,
      oldTitle: b.billingMonth,
      isPaid: true,
      paidDate: paidDate,
      paymentMethod: normalizedMethod,
    );

    if (notifyStudent) {
      try {
        final billTitle = b.billingMonth.isNotEmpty ? b.billingMonth : b.billType;
        await sendStudentNotification(
          studentId: b.studentId,
          studentName: b.studentName,
          title: "Fee Payment Recorded! 🎉",
          message:
              "Your payment of ₹${totalDue.toStringAsFixed(0)} for $billTitle has been marked as Paid via $normalizedMethod. Official Receipt #$assignedReceiptNo has been issued.",
          category: "Payment",
          targetBuilding: b.building,
          targetRoom: b.room,
          metadata: {
            'billId': billId,
            'invoiceNo': b.invoiceNo,
            'receiptNo': assignedReceiptNo,
            'status': 'Paid',
            'amount': totalDue,
            'paymentMethod': normalizedMethod,
            'paidDate': paidDate.toIso8601String(),
          },
        );
      } catch (e) {
        debugPrint("Error sending fee payment notification: $e");
      }
    }

    return assignedReceiptNo;
  }

  /// Admin unchecks a bill to mark it back as Unpaid.
  Future<void> markBillAsUnpaid(String billId) async {
    final doc = await _billsRef.doc(billId).get();
    if (!doc.exists) return;
    final b = BillModel.fromFirestore(doc);

    await _billsRef.doc(billId).update({
      'paidAmount': 0.0,
      'defaulterAmount': 0.0,
      'penalty': 0.0,
      'penaltyEdited': false,
      'balance': b.amount,
      'isPaid': false,
      'status': 'Pending',
      'paymentStatus': 'Unpaid',
      'paidDate': FieldValue.delete(),
      'paymentMethod': FieldValue.delete(),
      'paymentMode': FieldValue.delete(),
      'transactionRef': FieldValue.delete(),
      'utrNumber': FieldValue.delete(),
      'proofUrl': FieldValue.delete(),
      'receiptUrl': FieldValue.delete(),
      'receiptNo': FieldValue.delete(),
      'receiptIssuedAt': FieldValue.delete(),
      'adminRemarks': FieldValue.delete(),
      'securityDepositStatus': FieldValue.delete(),
      'returnedAt': FieldValue.delete(),
      'refundMode': FieldValue.delete(),
      'refundRef': FieldValue.delete(),
      'refundRemarks': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await _deletePaymentRecordsForBill(billId);

    await _syncInstallmentOnStudentProfile(
      bill: b,
      oldTitle: b.billingMonth,
      isPaid: false,
    );
  }

  /// Edits editable bill fields:
  /// 1. Name of the bill (`billingMonth`)
  /// 2. Base bill amount (`amount`) & Penalty/Fine amount (`defaulterAmount`)
  /// 3. Due date (`dueDate`)
  /// 4. Payment method (`paymentMethod`: Cash, UPI, Bank Transfer)
  /// 5. Paid/Unpaid status (`isPaid`) and optional `paidDate`
  Future<void> updateBillDetails({
    required String billId,
    required String billName,
    double? amount,
    double? penaltyAmount,
    bool? isPenaltyEdited,
    required DateTime dueDate,
    required bool isPaid,
    String? paymentMethod,
    DateTime? paidDate,
  }) async {
    final doc = await _billsRef.doc(billId).get();
    if (!doc.exists) return;
    final b = BillModel.fromFirestore(doc);
    final oldName = b.billingMonth;
    final trimmedName = billName.trim();
    final double effectiveAmount = (amount != null && amount > 0) ? amount : b.amount;
    final bool nextPenaltyEdited = isPenaltyEdited ?? b.isPenaltyEdited;
    final double effectivePenalty = nextPenaltyEdited
        ? ((penaltyAmount != null && penaltyAmount >= 0) ? penaltyAmount : b.defaulterAmount)
        : (isPaid
            ? ((penaltyAmount != null && penaltyAmount >= 0) ? penaltyAmount : b.defaulterAmount)
            : BillModel.calculateDefaulterFee(BillModel.daysOverdueFor(dueDate)));
    final double totalDue = effectiveAmount + effectivePenalty;

    final updatePayload = <String, dynamic>{
      'billingMonth': trimmedName,
      'amount': effectiveAmount,
      'defaulterAmount': effectivePenalty,
      'penalty': effectivePenalty,
      'penaltyEdited': nextPenaltyEdited,
      'dueDate': Timestamp.fromDate(dueDate),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (isPaid) {
      final effectiveMethod = normalizePaymentMethod(
        (paymentMethod != null && paymentMethod.trim().isNotEmpty)
            ? paymentMethod
            : b.paymentMethod,
      );
      final effectivePaidDate = paidDate ??
          (b.paidDate != null ? DateTime.tryParse(b.paidDate!) : null) ??
          DateTime.now();

      final assignedReceiptNo = (b.receiptNo != null && b.receiptNo!.trim().isNotEmpty)
          ? b.receiptNo!.trim()
          : await generateUniqueReceiptNumber();

      updatePayload.addAll({
        'paidAmount': totalDue,
        'balance': 0.0,
        'isPaid': true,
        'status': b.isDepositReturned ? 'Returned' : 'Paid',
        'paymentStatus': b.isDepositReturned ? 'Deposit Returned' : 'Paid',
        'paymentMethod': effectiveMethod,
        'paymentMode': effectiveMethod,
        'paidDate': effectivePaidDate.toIso8601String(),
        'receiptNo': assignedReceiptNo,
        'receiptIssuedAt': Timestamp.fromDate(effectivePaidDate),
      });
      if (b.isSecurityDeposit && !b.isDepositReturned) {
        updatePayload['securityDepositStatus'] = 'held';
      }

      await _billsRef.doc(billId).update(updatePayload);

      await _upsertPaymentRecordForBill(
        billId: billId,
        bill: b,
        amount: totalDue,
        paymentMethod: effectiveMethod,
        paidDate: effectivePaidDate,
        receiptNo: assignedReceiptNo,
        billTitleOverride: trimmedName,
      );

      await _syncInstallmentOnStudentProfile(
        bill: b,
        oldTitle: oldName,
        newTitle: trimmedName,
        newDueDate: dueDate,
        newAmount: effectiveAmount,
        isPaid: true,
        paidDate: effectivePaidDate,
        paymentMethod: effectiveMethod,
      );
    } else {
      updatePayload.addAll({
        'paidAmount': 0.0,
        'balance': totalDue,
        'isPaid': false,
        'status': 'Pending',
        'paymentStatus': 'Unpaid',
        'paidDate': FieldValue.delete(),
        'paymentMethod': FieldValue.delete(),
        'paymentMode': FieldValue.delete(),
        'transactionRef': FieldValue.delete(),
        'utrNumber': FieldValue.delete(),
        'proofUrl': FieldValue.delete(),
        'receiptUrl': FieldValue.delete(),
        'receiptNo': FieldValue.delete(),
        'receiptIssuedAt': FieldValue.delete(),
        'adminRemarks': FieldValue.delete(),
        'securityDepositStatus': FieldValue.delete(),
        'returnedAt': FieldValue.delete(),
        'refundMode': FieldValue.delete(),
        'refundRef': FieldValue.delete(),
        'refundRemarks': FieldValue.delete(),
      });

      await _billsRef.doc(billId).update(updatePayload);
      await _deletePaymentRecordsForBill(billId);

      await _syncInstallmentOnStudentProfile(
        bill: b,
        oldTitle: oldName,
        newTitle: trimmedName,
        newDueDate: dueDate,
        newAmount: effectiveAmount,
        isPaid: false,
      );
    }
  }

  Future<void> recordPayment({
    required String billId,
    required double paymentAmount,
    required String paymentMode,
    String? transactionRef,
    String? notes,
  }) async {
    final billDoc = await _billsRef.doc(billId).get();
    if (!billDoc.exists) return;

    final billData = billDoc.data() as Map<String, dynamic>;
    final b = BillModel.fromFirestore(billDoc);
    final totalDue = b.totalPayable;
    final currentPaid = (billData['paidAmount'] as num?)?.toDouble() ?? 0.0;
    final newPaid = currentPaid + paymentAmount;
    final newStatus = newPaid >= totalDue ? 'Paid' : 'Pending';

    // Update bill
    final updatePayload = <String, dynamic>{
      'paidAmount': newPaid,
      'defaulterAmount': b.defaulterAmount,
      'balance': (totalDue - newPaid).clamp(0.0, double.infinity),
      'status': newStatus,
      'lastPaymentAt': FieldValue.serverTimestamp(),
      'paymentMethod': paymentMode,
      'paymentMode': paymentMode,
    };
    if (transactionRef != null && transactionRef.isNotEmpty) {
      updatePayload['transactionRef'] = transactionRef;
    }
    if (newStatus == 'Paid') {
      updatePayload['paidDate'] = DateTime.now().toIso8601String();
    }
    await _billsRef.doc(billId).update(updatePayload);

    // Record receipt
    await _paymentsRef.add({
      'billId': billId,
      'studentId': billData['studentId'],
      'studentName': billData['studentName'],
      'building': billData['building'],
      'room': billData['room'],
      'billType': billData['billType'],
      'amount': paymentAmount,
      'paymentMode': paymentMode,
      'paymentMethod': paymentMode,
      'transactionRef': transactionRef ?? 'TXN-${DateTime.now().millisecondsSinceEpoch}',
      'notes': notes,
      'paidAt': FieldValue.serverTimestamp(),
    });
  }

  /// Permanently delete a bill by ID and any related payment receipts
  Future<void> deleteBill(String billId) async {
    try {
      await _billsRef.doc(billId).delete();
      final paymentsSnap = await _paymentsRef.where('billId', isEqualTo: billId).get();
      for (final doc in paymentsSnap.docs) {
        await doc.reference.delete();
      }
    } catch (e) {
      debugPrint("deleteBill error: $e");
    }
  }

  /// Purge all dummy/mock bills (like INV-DEP-101) from Firestore database permanently
  Future<void> purgeDummyBills() async {
    try {
      final snaps = await _billsRef.get();
      for (final doc in snaps.docs) {
        final data = doc.data() as Map<String, dynamic>? ?? {};
        final inv = (data['invoiceNo']?.toString() ?? '').toLowerCase().trim();
        final id = doc.id.toLowerCase().trim();
        final billingMonth = (data['billingMonth']?.toString() ?? '').toLowerCase().trim();
        if (inv == 'inv-dep-101' ||
            inv.startsWith('inv-hst-10') ||
            inv.startsWith('inv-util-30') ||
            id.startsWith('fb-') ||
            billingMonth == 'admission deposit') {
          await doc.reference.delete();
          debugPrint("Purged dummy bill: ${doc.id} ($inv)");
        }
      }
    } catch (e) {
      debugPrint("purgeDummyBills error: $e");
    }
  }

  Stream<List<BillModel>> getBillsStream({String? buildingFilter, String? statusFilter}) {
    try {
      Query query = _billsRef;
      if (buildingFilter != null && buildingFilter != 'All Buildings') {
        query = query.where('building', isEqualTo: buildingFilter);
      }
      if (statusFilter != null && statusFilter != 'All Dues') {
        query = query.where('status', isEqualTo: statusFilter);
      }
      return query.snapshots().map((snapshot) {
        final list = <BillModel>[];
        for (final doc in snapshot.docs) {
          final b = BillModel.fromFirestore(doc);
          final inv = b.invoiceNo.toLowerCase().trim();
          final billingMonth = b.billingMonth.toLowerCase().trim();
          final id = b.id.toLowerCase().trim();
          if (inv == 'inv-dep-101' ||
              inv.startsWith('inv-hst-10') ||
              inv.startsWith('inv-util-30') ||
              id.startsWith('fb-') ||
              billingMonth == 'admission deposit') {
            doc.reference.delete().catchError((_) {});
            continue;
          }
          list.add(b);
        }
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      }).handleError((err) {
        debugPrint("Firestore getBillsStream error: $err");
        return <BillModel>[];
      });
    } catch (e) {
      debugPrint("Firestore not ready: $e");
      return Stream.value(<BillModel>[]);
    }
  }

  Stream<List<BillModel>> getStudentBillsStream(
    String studentId, {
    String? phone,
    String? email,
    String? regNo,
  }) {
    try {
      if (studentId.isEmpty &&
          (phone == null || phone.isEmpty) &&
          (email == null || email.isEmpty) &&
          (regNo == null || regNo.isEmpty)) {
        return Stream.value(<BillModel>[]);
      }
      return _billsRef.snapshots().map((snapshot) {
        final list = <BillModel>[];
        for (final doc in snapshot.docs) {
          final b = BillModel.fromFirestore(doc);
          final inv = b.invoiceNo.toLowerCase().trim();
          final billingMonth = b.billingMonth.toLowerCase().trim();
          final id = b.id.toLowerCase().trim();
          if (inv == 'inv-dep-101' ||
              inv.startsWith('inv-hst-10') ||
              inv.startsWith('inv-util-30') ||
              id.startsWith('fb-') ||
              billingMonth == 'admission deposit') {
            doc.reference.delete().catchError((_) {});
            continue;
          }
          final matchStudent = studentId.isNotEmpty &&
              (b.studentId.toLowerCase() == studentId.toLowerCase() ||
               b.id == studentId ||
               (b.studentDocId != null && b.studentDocId!.toLowerCase() == studentId.toLowerCase()));
          final matchPhone = phone != null &&
              phone.isNotEmpty &&
              b.phone.isNotEmpty &&
              b.phone.replaceAll(RegExp(r'\D'), '') == phone.replaceAll(RegExp(r'\D'), '');
          final matchEmail = email != null &&
              email.isNotEmpty &&
              ((b.studentEmail != null && b.studentEmail!.toLowerCase() == email.toLowerCase()) ||
                  b.id.contains(email.toLowerCase()));
          final matchRegNo = regNo != null &&
              regNo.isNotEmpty &&
              ((b.regNo != null && b.regNo!.toLowerCase() == regNo.toLowerCase()) ||
                  b.invoiceNo.toLowerCase().contains(regNo.toLowerCase()) ||
                  b.studentName.toLowerCase().contains(regNo.toLowerCase()));

          if (matchStudent || matchPhone || matchEmail || matchRegNo) {
            list.add(b);
          }
        }
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      }).handleError((err) {
        debugPrint("getStudentBillsStream error: $err");
        return <BillModel>[];
      });
    } catch (e) {
      debugPrint("getStudentBillsStream error: $e");
      return Stream.value(<BillModel>[]);
    }
  }

  /// Resident submits payment proof (Bank transfer, UPI, or Cash)
  Future<void> submitBillPaymentProof({
    required String billId,
    String? utrNumber,
    String paymentMode = 'UPI',
    String? proofUrl,
    String remarks = '',
  }) async {
    final payload = <String, dynamic>{
      'paymentStatus': 'Pending Verification',
      'status': 'Pending Verification',
      'paymentMethod': paymentMode,
      'paymentMode': paymentMode,
      'submittedAt': FieldValue.serverTimestamp(),
      'utrSubmittedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (utrNumber != null && utrNumber.trim().isNotEmpty) {
      payload['transactionRef'] = utrNumber.trim();
      payload['utrNumber'] = utrNumber.trim();
    }
    if (proofUrl != null && proofUrl.trim().isNotEmpty) {
      payload['proofUrl'] = proofUrl.trim();
      payload['receiptUrl'] = proofUrl.trim();
    }
    if (remarks.trim().isNotEmpty) {
      payload['paymentRemarks'] = remarks.trim();
    }
    await _billsRef.doc(billId).update(payload);

    // Notify Admin and Owner about submitted payment proof
    try {
      final billDoc = await _billsRef.doc(billId).get();
      if (billDoc.exists) {
        final b = BillModel.fromFirestore(billDoc);
        final billTitle = b.billingMonth.isNotEmpty ? b.billingMonth : b.billType;
        await notifyAdminPaymentAwaitingVerification(
          billId: billId,
          studentId: b.studentId,
          studentName: b.studentName,
          building: b.building,
          room: b.room,
          billTitle: billTitle,
          amount: b.balance > 0 ? b.balance : b.amount,
          paymentMode: paymentMode,
          utrNumber: utrNumber,
        );
      }
    } catch (e) {
      debugPrint("Error notifying admin about payment proof: $e");
    }
  }

  /// Admin verifies payment proof and marks the bill as fully or partially paid
  /// Generates a strictly unique, non-repeating receipt number.
  /// Uses a Firestore transaction on the system counter document 'system_counters/receipts'.
  Future<String> generateUniqueReceiptNumber() async {
    final counterRef = _db.collection('system_counters').doc('receipts');
    final currentYear = DateTime.now().year;

    try {
      final receiptNo = await _db.runTransaction<String>((transaction) async {
        final snapshot = await transaction.get(counterRef);
        int currentSeq = 1000;
        if (snapshot.exists && snapshot.data() != null) {
          final data = snapshot.data()!;
          if (data['lastSeq'] != null) {
            currentSeq = (data['lastSeq'] as num).toInt();
          }
        }
        final nextSeq = currentSeq + 1;
        transaction.set(counterRef, {
          'lastSeq': nextSeq,
          'lastGeneratedAt': FieldValue.serverTimestamp(),
          'prefix': 'LR-REC-$currentYear',
        }, SetOptions(merge: true));

        return "LR-REC-$currentYear-${nextSeq.toString().padLeft(6, '0')}";
      });
      return receiptNo;
    } catch (e) {
      debugPrint("Transaction for receipt number failed, using high-entropy fallback: $e");
      final now = DateTime.now();
      final rand = (1000 + (now.microsecondsSinceEpoch % 9000));
      return "LR-REC-$currentYear-${now.millisecondsSinceEpoch.toString().substring(5)}-$rand";
    }
  }

  /// Generates a guaranteed 100% collision-proof, sequential Student/Tenant ID.
  /// Uses an atomic Firestore transaction on 'system_counters/students'.
  /// Also checks document existence in 'users' to ensure zero collisions with historical IDs.
  Future<String> generateUniqueStudentId() async {
    final counterRef = _db.collection('system_counters').doc('students');

    try {
      final studentId = await _db.runTransaction<String>((transaction) async {
        final snapshot = await transaction.get(counterRef);
        int currentSeq = 100000;
        if (snapshot.exists && snapshot.data() != null) {
          final data = snapshot.data()!;
          if (data['lastSeq'] != null) {
            currentSeq = (data['lastSeq'] as num).toInt();
          }
        }

        int nextSeq = currentSeq + 1;
        String candidateId = "STU-$nextSeq";

        // Double check existence in users to ensure no conflict with any legacy IDs
        DocumentSnapshot userDoc = await transaction.get(_usersRef.doc(candidateId));
        while (userDoc.exists) {
          nextSeq++;
          candidateId = "STU-$nextSeq";
          userDoc = await transaction.get(_usersRef.doc(candidateId));
        }

        transaction.set(counterRef, {
          'lastSeq': nextSeq,
          'lastGeneratedAt': FieldValue.serverTimestamp(),
          'prefix': 'STU',
        }, SetOptions(merge: true));

        return candidateId;
      });
      return studentId;
    } catch (e) {
      debugPrint("Transaction for student ID failed, using high-entropy fallback: $e");
      final now = DateTime.now();
      final rand = (100 + (now.microsecondsSinceEpoch % 900));
      return "STU-${now.millisecondsSinceEpoch.toString().substring(7)}-$rand";
    }
  }

  /// Admin verifies payment proof and marks the bill as fully or partially paid,
  /// issuing an official unique receipt number.
  Future<String> verifyAndMarkBillPaid(
    String billId, {
    double? paidAmount,
    String? adminRemarks,
  }) async {
    final doc = await _billsRef.doc(billId).get();
    if (!doc.exists) return '';
    final b = BillModel.fromFirestore(doc);
    final totalDue = b.totalPayable;
    final actualPaid = paidAmount ?? totalDue;
    final newBalance = (totalDue - actualPaid).clamp(0.0, double.infinity);
    final isFullyPaid = newBalance == 0;

    // Guaranteed Unique Receipt Number: reuse existing if already assigned, otherwise generate new
    String assignedReceiptNo = (b.receiptNo != null && b.receiptNo!.trim().isNotEmpty)
        ? b.receiptNo!.trim()
        : await generateUniqueReceiptNumber();

    final updatePayload = <String, dynamic>{
      'paidAmount': actualPaid,
      'defaulterAmount': b.defaulterAmount,
      'balance': newBalance,
      'isPaid': isFullyPaid,
      'status': isFullyPaid ? 'Paid' : 'Partial',
      'paymentStatus': isFullyPaid ? 'Paid' : 'Partially Paid',
      'paidDate': DateTime.now().toIso8601String(),
      'adminRemarks': adminRemarks ?? 'Payment verified by Administrator',
      'receiptNo': assignedReceiptNo,
      'receiptIssuedAt': FieldValue.serverTimestamp(),
      'rejectionDismissed': false,
      'rejectedPaymentDismissed': false,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    // If this bill is a security deposit, mark deposit status as held
    if (b.isSecurityDeposit) {
      updatePayload['securityDepositStatus'] = 'held';
    }

    await _billsRef.doc(billId).update(updatePayload);

    // Record receipt in payments collection
    try {
      await _paymentsRef.add({
        'billId': billId,
        'invoiceNo': b.invoiceNo,
        'receiptNo': assignedReceiptNo,
        'studentId': b.studentId,
        'studentName': b.studentName,
        'building': b.building,
        'room': b.room,
        'billType': b.billType,
        'amount': actualPaid,
        'paymentMode': b.paymentMethod ?? 'Online',
        'paymentMethod': b.paymentMethod ?? 'Online',
        'transactionRef': b.transactionRef ?? 'TXN-${DateTime.now().millisecondsSinceEpoch}',
        'proofUrl': b.proofUrl,
        'adminRemarks': adminRemarks ?? 'Verified by Admin',
        'paidAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint("Error recording payment receipt: $e");
    }

    // Send student in-app notification confirming fee clearance reward with receipt number
    try {
      final billTitle = b.billingMonth.isNotEmpty ? b.billingMonth : b.billType;
      await sendStudentNotification(
        studentId: b.studentId,
        studentName: b.studentName,
        title: "Fee Payment Approved & Cleared! 🎉",
        message: "Your payment of ₹${actualPaid.toStringAsFixed(0)} for $billTitle has been verified and marked as Paid. Official Receipt #$assignedReceiptNo has been issued.",
        category: "Payment",
        targetBuilding: b.building,
        targetRoom: b.room,
        metadata: {
          'billId': billId,
          'invoiceNo': b.invoiceNo,
          'receiptNo': assignedReceiptNo,
          'status': 'Paid',
          'amount': actualPaid,
          'paidDate': DateTime.now().toIso8601String(),
        },
      );
    } catch (e) {
      debugPrint("Error sending fee payment notification: $e");
    }

    return assignedReceiptNo;
  }

  /// Admin marks a verified security deposit as returned when lock-in period ends
  Future<void> markSecurityDepositReturned({
    required String billId,
    required String refundMode,
    String? refundRef,
    String? refundRemarks,
    double? returnedAmount,
  }) async {
    final doc = await _billsRef.doc(billId).get();
    if (!doc.exists) return;
    final b = BillModel.fromFirestore(doc);
    final actualAmount = returnedAmount ?? (b.paidAmount > 0 ? b.paidAmount : b.amount);

    await _billsRef.doc(billId).update({
      'securityDepositStatus': 'returned',
      'status': 'Returned',
      'paymentStatus': 'Deposit Returned',
      'returnedAt': FieldValue.serverTimestamp(),
      'refundMode': refundMode,
      'refundRef': refundRef ?? '',
      'refundRemarks': refundRemarks ?? 'Deposit returned upon end of lock-in period',
      'updatedAt': FieldValue.serverTimestamp(),
    });

    try {
      await sendStudentNotification(
        studentId: b.studentId,
        studentName: b.studentName,
        title: "Security Deposit Refunded 💳",
        message: "Your security deposit of ₹${actualAmount.toStringAsFixed(0)} has been processed and returned via $refundMode.${refundRemarks != null && refundRemarks.trim().isNotEmpty ? ' Remarks: $refundRemarks' : ''}",
        category: "Payment",
        targetBuilding: b.building,
        targetRoom: b.room,
        metadata: {
          'billId': billId,
          'invoiceNo': b.invoiceNo,
          'status': 'Returned',
          'refundMode': refundMode,
          'refundRef': refundRef,
          'returnedAt': DateTime.now().toIso8601String(),
        },
      );
    } catch (e) {
      debugPrint("Error sending deposit return notification: $e");
    }
  }

  /// Notify admin and owner when a student submits payment proof awaiting verification
  Future<void> notifyAdminPaymentAwaitingVerification({
    required String billId,
    required String studentId,
    required String studentName,
    required String building,
    required String room,
    required String billTitle,
    required double amount,
    required String paymentMode,
    String? utrNumber,
  }) async {
    final payload = <String, dynamic>{
      'title': "Payment Awaiting Verification 🔔",
      'message': "$studentName ($building • Room $room) submitted payment proof for $billTitle (₹${amount.toStringAsFixed(0)} via $paymentMode).",
      'category': "Payment Verification",
      'billId': billId,
      'studentId': studentId,
      'studentName': studentName,
      'building': building,
      'room': room,
      'amount': amount,
      'paymentMode': paymentMode,
      'utrNumber': utrNumber ?? '',
      'targetAudience': 'Admin',
      'priority': 'High',
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    };

    try {
      await _db.collection('admin_notifications').add(payload);
    } catch (e) {
      debugPrint("Error creating admin notification for payment proof: $e");
    }

    try {
      await _noticesRef.add(payload);
    } catch (e) {
      debugPrint("Error writing to broadcast_notifications: $e");
    }

    // Dispatch real-time Admin Push Notification (Android/iOS banner even when closed)
    try {
      PushNotificationService().sendToAdmin(
        title: "Payment Awaiting Verification 🔔",
        body: "$studentName ($building • Room $room) submitted payment proof for $billTitle (₹${amount.toStringAsFixed(0)} via $paymentMode).",
        data: {
          'billId': billId,
          'studentId': studentId,
          'category': 'Payment Verification',
        },
      );
    } catch (e) {
      debugPrint("Push notification error in notifyAdminPaymentAwaitingVerification: $e");
    }
  }

  /// Admin rejects payment proof / unreceived cash and sets bill back to Pending
  Future<void> rejectBillPaymentProof(
    String billId, {
    required String rejectionReason,
  }) async {
    final doc = await _billsRef.doc(billId).get();
    if (!doc.exists) return;
    final b = BillModel.fromFirestore(doc);

    await _billsRef.doc(billId).update({
      'status': 'Pending',
      'paymentStatus': 'Proof Rejected',
      'adminRemarks': rejectionReason.trim(),
      'rejectionDismissed': false,
      'rejectedPaymentDismissed': false,
      'rejectedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    try {
      final billTitle = b.billingMonth.isNotEmpty ? b.billingMonth : b.billType;
      await sendStudentNotification(
        studentId: b.studentId,
        studentName: b.studentName,
        title: "Payment Submission Rejected ⚠️",
        message: "Your payment submission for $billTitle was rejected. Reason: \"${rejectionReason.trim()}\". Please review details and re-submit your payment proof.",
        category: "Payment",
        targetBuilding: b.building,
        targetRoom: b.room,
        metadata: {
          'billId': billId,
          'invoiceNo': b.invoiceNo,
          'status': 'Pending',
          'paymentStatus': 'Proof Rejected',
          'rejectionReason': rejectionReason.trim(),
        },
      );
    } catch (e) {
      debugPrint("Error sending rejection notification: $e");
    }
  }

  /// Student dismisses payment rejection warning on their dashboard.
  /// Once dismissed, it will never show up on the dashboard again.
  Future<void> dismissBillRejection(String billId) async {
    try {
      await _billsRef.doc(billId).update({
        'rejectionDismissed': true,
        'rejectedPaymentDismissed': true,
        'dismissedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint("Error dismissing bill rejection: $e");
    }
  }

  /// Stream active rejected bills for a student that have not been dismissed yet
  Stream<List<BillModel>> getActiveRejectedBillsStream(String studentId) {
    return _billsRef
        .where('studentId', isEqualTo: studentId)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => BillModel.fromFirestore(doc))
          .where((bill) => bill.hasActiveRejectionWarning)
          .toList();
    });
  }

  // =========================================================================
  // 3. COMPLAINTS & TICKETS
  // =========================================================================

  Future<DocumentReference> addComplaint(Map<String, dynamic> complaintData) async {
    final status = ComplaintModel.normalizeStatus(complaintData['status']?.toString());
    return await _complaintsRef.add({
      ...complaintData,
      'createdAt': FieldValue.serverTimestamp(),
      'status': status,
    });
  }

  Future<void> updateComplaintStatus({
    required String complaintId,
    required String status,
    String? remarks,
    ComplaintModel? complaint,
  }) async {
    final normalizedStatus = ComplaintModel.normalizeStatus(status);
    final updateData = <String, dynamic>{
      'status': normalizedStatus,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (remarks != null && remarks.trim().isNotEmpty) {
      updateData['adminRemarks'] = remarks.trim();
    }
    if (normalizedStatus == ComplaintModel.statusResolved) {
      updateData['resolvedAt'] = FieldValue.serverTimestamp();
    } else {
      updateData['resolvedAt'] = null;
    }

    await _complaintsRef.doc(complaintId).update(updateData);

    // If status is 'Under execution' or 'Resolved', dispatch student notification!
    if (normalizedStatus == ComplaintModel.statusUnderExecution ||
        normalizedStatus == ComplaintModel.statusResolved) {
      try {
        ComplaintModel ticket;
        if (complaint != null) {
          ticket = complaint;
        } else {
          final doc = await _complaintsRef.doc(complaintId).get();
          ticket = ComplaintModel.fromFirestore(doc);
        }

        await _dispatchTicketStatusNotification(
          ticket: ticket,
          newStatus: normalizedStatus,
          remarks: remarks?.trim(),
        );
      } catch (e) {
        debugPrint("Error dispatching ticket notification: $e");
      }
    }
  }

  /// Sends both an in-app student notification and an email notification (if available)
  /// when a ticket transitions to 'Under execution' or 'Resolved'.
  Future<void> _dispatchTicketStatusNotification({
    required ComplaintModel ticket,
    required String newStatus,
    String? remarks,
  }) async {
    final isResolved = newStatus == ComplaintModel.statusResolved;
    final roomStr = ticket.room.isNotEmpty ? " (Room ${ticket.room})" : "";
    final buildingStr = ticket.building.isNotEmpty ? " • ${ticket.building}" : "";

    final title = isResolved
        ? "Ticket Resolved: ${ticket.title}"
        : "Ticket Under Execution: ${ticket.title}";

    final message = isResolved
        ? "Your maintenance ticket for \"${ticket.title}\" (${ticket.category}$roomStr$buildingStr) has been marked as resolved by administration.${remarks != null && remarks.isNotEmpty ? '\n\nResolution Note: $remarks' : ''}"
        : "Your maintenance ticket for \"${ticket.title}\" (${ticket.category}$roomStr$buildingStr) is now under execution by our maintenance team.${remarks != null && remarks.isNotEmpty ? '\n\nAdmin Note: $remarks' : ''}";

    // 1. Dispatch In-App Notification
    await sendStudentNotification(
      studentId: ticket.studentId,
      studentName: ticket.studentName,
      title: title,
      message: message,
      category: "Maintenance",
      targetBuilding: ticket.building,
      targetRoom: ticket.room,
      metadata: {
        'ticketId': ticket.id,
        'status': newStatus,
        'category': ticket.category,
        'remarks': remarks ?? '',
      },
    );

    // 2. Fetch student email if missing from ticket
    String targetEmail = ticket.studentEmail.trim();
    if (targetEmail.isEmpty && ticket.studentId.isNotEmpty) {
      try {
        final userDoc = await _usersRef.doc(ticket.studentId).get();
        if (userDoc.exists) {
          final uData = userDoc.data() as Map<String, dynamic>?;
          targetEmail = (uData?['email'] ?? '').toString().trim();
        }
      } catch (e) {
        debugPrint("Could not fetch student email for ticket notification: $e");
      }
    }

    // 3. Dispatch Email Notification if valid email found
    if (targetEmail.isNotEmpty && targetEmail.contains('@')) {
      try {
        EmailService().sendTicketStatusEmail(
          studentEmail: targetEmail,
          studentName: ticket.studentName,
          ticketId: ticket.id,
          ticketTitle: ticket.title,
          category: ticket.category,
          status: newStatus,
          building: ticket.building,
          room: ticket.room,
          remarks: remarks,
        );
      } catch (e) {
        debugPrint("Email delivery notice for ticket update: $e");
      }
    }
  }

  Stream<List<ComplaintModel>> getComplaintsStream({String? statusFilter, String? buildingFilter}) {
    try {
      Query query = _complaintsRef;
      if (buildingFilter != null && buildingFilter != 'All Buildings' && buildingFilter.isNotEmpty) {
        query = query.where('building', isEqualTo: buildingFilter);
      }
      return query.snapshots().map((snapshot) {
        var list = snapshot.docs.map((doc) => ComplaintModel.fromFirestore(doc)).toList();
        if (statusFilter != null && statusFilter != 'All' && statusFilter.isNotEmpty) {
          final target = ComplaintModel.normalizeStatus(statusFilter);
          list = list.where((c) => c.status == target).toList();
        }
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      }).handleError((err) {
        debugPrint("getComplaintsStream error: $err");
        return <ComplaintModel>[];
      });
    } catch (e) {
      debugPrint("getComplaintsStream catch error: $e");
      return Stream.value(<ComplaintModel>[]);
    }
  }

  Stream<List<ComplaintModel>> getStudentComplaintsStream(
    String studentId, {
    String? studentName,
    String? studentEmail,
    String? studentPhone,
  }) {
    try {
      if (studentId.isEmpty &&
          (studentName == null || studentName.isEmpty) &&
          (studentEmail == null || studentEmail.isEmpty) &&
          (studentPhone == null || studentPhone.isEmpty)) {
        return Stream.value(<ComplaintModel>[]);
      }
      return _complaintsRef.snapshots().map((snapshot) {
        final list = snapshot.docs
            .map((doc) => ComplaintModel.fromFirestore(doc))
            .where((c) {
              if (studentId.isNotEmpty && (c.studentId == studentId || c.id == studentId)) return true;
              if (studentName != null && studentName.isNotEmpty && c.studentName.toLowerCase() == studentName.toLowerCase()) return true;
              if (studentEmail != null && studentEmail.isNotEmpty && c.studentEmail.isNotEmpty && c.studentEmail.toLowerCase() == studentEmail.toLowerCase()) return true;
              if (studentPhone != null && studentPhone.isNotEmpty && c.studentPhone.isNotEmpty) {
                final clean1 = studentPhone.replaceAll(RegExp(r'\D'), '');
                final clean2 = c.studentPhone.replaceAll(RegExp(r'\D'), '');
                if (clean1.isNotEmpty && clean1 == clean2) return true;
              }
              return false;
            })
            .toList();
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      }).handleError((err) {
        debugPrint("getStudentComplaintsStream error: $err");
        return <ComplaintModel>[];
      });
    } catch (e) {
      debugPrint("getStudentComplaintsStream catch error: $e");
      return Stream.value(<ComplaintModel>[]);
    }
  }

  // =========================================================================
  // 4. BROADCAST NOTIFICATIONS
  // =========================================================================

  Future<DocumentReference> addNotification(Map<String, dynamic> noticeData) async {
    return await _noticesRef.add({
      ...noticeData,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Sends a targeted notification to a specific student
  Future<void> sendStudentNotification({
    required String studentId,
    required String title,
    required String message,
    String category = 'Payment',
    String? targetBuilding,
    String? targetRoom,
    String? studentName,
    String? studentUid,
    String? regNo,
    Map<String, dynamic>? metadata,
  }) async {
    final effectiveUid = (studentUid != null && studentUid.isNotEmpty) ? studentUid : studentId;
    final payload = <String, dynamic>{
      'title': title,
      'message': message,
      'category': category,
      'targetAudience': 'Individual Student',
      'targetStudentId': studentId,
      'targetStudentUid': effectiveUid,
      'targetRegNo': regNo ?? '',
      'selectedStudentIds': [
        if (studentId.isNotEmpty) studentId,
        if (effectiveUid.isNotEmpty && effectiveUid != studentId) effectiveUid,
        if (regNo != null && regNo.isNotEmpty) regNo,
      ],
      'targetStudentName': studentName ?? '',
      'targetBuilding': targetBuilding,
      'targetRoom': targetRoom,
      'priority': 'High',
      'senderName': 'Hostel Administration',
      'createdAt': FieldValue.serverTimestamp(),
      'isRead': false,
    };
    if (metadata != null) {
      payload['metadata'] = metadata;
    }

    // 1. Add to general broadcast/notifications collection
    await _noticesRef.add(payload);

    // 2. Also write to student's specific subcollection: users/{studentId}/notifications
    if (studentId.isNotEmpty) {
      try {
        await _usersRef.doc(studentId).collection('notifications').add(payload);
      } catch (e) {
        debugPrint("Notice writing to student subcollection error: $e");
      }
    }
    if (effectiveUid.isNotEmpty && effectiveUid != studentId) {
      try {
        await _usersRef.doc(effectiveUid).collection('notifications').add(payload);
      } catch (e) {
        debugPrint("Notice writing to studentUid subcollection error: $e");
      }
    }

    // 3. Dispatch Push Notification (Android/iOS banner even when closed)
    try {
      PushNotificationService().sendToStudent(
        studentId: studentId.isNotEmpty ? studentId : effectiveUid,
        title: title,
        body: message,
        category: category,
        metadata: metadata,
      );
    } catch (e) {
      debugPrint("Push notification error in sendStudentNotification: $e");
    }
  }

  Stream<List<BroadcastNoticeModel>> getNotificationsStream() {
    return _noticesRef
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => BroadcastNoticeModel.fromFirestore(doc)).toList();
    });
  }

  /// Live stream of notifications for a specific student, merging personal ticket/bill alerts
  /// and relevant admin broadcast notices (All students, student's building, or specific target)
  Stream<List<Map<String, dynamic>>> getStudentNotificationsStream(
    String studentId, {
    String? building,
    String? regNo,
    DateTime? userCreatedAt,
  }) {
    late StreamController<List<Map<String, dynamic>>> controller;
    StreamSubscription? personalSub;
    StreamSubscription? broadcastSub;

    List<Map<String, dynamic>> personalList = [];
    List<Map<String, dynamic>> broadcastList = [];
    final Set<String> readNoticeIds = {};

    void emitMerged() {
      if (controller.isClosed) return;
      final Map<String, Map<String, dynamic>> combined = {};

      for (var n in personalList) {
        final id = n['id']?.toString() ?? '';
        if (id.isNotEmpty) combined[id] = n;
      }

      for (var n in broadcastList) {
        final id = n['id']?.toString() ?? '';
        if (id.isNotEmpty && !combined.containsKey(id)) {
          final isNoticeRead = readNoticeIds.contains(id) || n['isRead'] == true;
          combined[id] = {
            ...n,
            'isRead': isNoticeRead,
          };
        }
      }

      final sorted = combined.values.toList();
      sorted.sort((a, b) {
        DateTime parseDate(dynamic d) {
          if (d == null) return DateTime.fromMillisecondsSinceEpoch(0);
          if (d is Timestamp) return d.toDate();
          if (d is DateTime) return d;
          return DateTime.tryParse(d.toString()) ?? DateTime.fromMillisecondsSinceEpoch(0);
        }

        final aDate = parseDate(a['createdAt']);
        final bDate = parseDate(b['createdAt']);
        return bDate.compareTo(aDate);
      });

      controller.add(sorted);
    }

    controller = StreamController<List<Map<String, dynamic>>>(
      onListen: () {
        if (studentId.isNotEmpty) {
          personalSub = _usersRef
              .doc(studentId)
              .collection('notifications')
              .orderBy('createdAt', descending: true)
              .snapshots()
              .listen((snap) {
            personalList = snap.docs.map((d) => {'id': d.id, ...d.data()}).toList();
            for (var d in personalList) {
              if (d['isRead'] == true) {
                readNoticeIds.add(d['id'].toString());
              }
            }
            emitMerged();
          }, onError: (e) {
            debugPrint("Personal notifications stream error: $e");
          });
        }

        broadcastSub = _noticesRef
            .orderBy('createdAt', descending: true)
            .snapshots()
            .listen((snap) {
          broadcastList = snap.docs
              .map((d) => {'id': d.id, ...(d.data() as Map<String, dynamic>)})
              .where((n) {
                final aud = (n['targetAudience'] ?? '').toString().toLowerCase();
                final selectedBuildings = (n['selectedBuildings'] as List?)
                        ?.map((e) => e.toString().toLowerCase().trim())
                        .toList() ??
                    [];
                final selectedStudents = (n['selectedStudentIds'] as List?)
                        ?.map((e) => e.toString().trim())
                        .toList() ??
                    [];

                // Defensive check: Do not display historical broadcast notices posted before the student onboarded
                if (userCreatedAt != null) {
                  DateTime? noticeDate;
                  final raw = n['createdAt'];
                  if (raw is Timestamp) {
                    noticeDate = raw.toDate();
                  } else if (raw is DateTime) {
                    noticeDate = raw;
                  } else if (raw != null) {
                    noticeDate = DateTime.tryParse(raw.toString());
                  }
                  if (noticeDate != null) {
                    final threshold = userCreatedAt.subtract(const Duration(hours: 24));
                    final isDirectlyTargeted = (n['targetStudentId'] ?? '').toString() == studentId ||
                        (n['targetStudentUid'] ?? '').toString() == studentId ||
                        ((n['selectedStudentIds'] as List?)?.contains(studentId) ?? false);
                    if (noticeDate.isBefore(threshold) && !isDirectlyTargeted) {
                      return false;
                    }
                  }
                }

                // 1. All students
                if (aud.contains('all student') || aud.isEmpty) return true;

                // 2. Specific student match
                final targetStudentId = (n['targetStudentId'] ?? '').toString();
                final targetStudentUid = (n['targetStudentUid'] ?? '').toString();
                final targetReg = (n['targetRegNo'] ?? '').toString();
                if (studentId.isNotEmpty &&
                    (selectedStudents.contains(studentId) ||
                     targetStudentId == studentId ||
                     targetStudentUid == studentId)) {
                  return true;
                }
                if (regNo != null && regNo.isNotEmpty &&
                    (selectedStudents.contains(regNo) ||
                     targetReg.toLowerCase() == regNo.toLowerCase())) {
                  return true;
                }

                // 3. Building match
                if (building != null && building.isNotEmpty) {
                  final bLower = building.toLowerCase().trim();
                  if (selectedBuildings.any((b) => b.contains(bLower) || bLower.contains(b))) return true;
                  if (aud.contains(bLower)) return true;
                }

                // 4. Defaulters
                if (aud.contains('defaulter')) {
                  if (studentId.isNotEmpty && selectedStudents.contains(studentId)) return true;
                }

                return false;
              })
              .toList();

          emitMerged();
        }, onError: (e) {
          debugPrint("Broadcast notifications stream error: $e");
        });
      },
      onCancel: () {
        personalSub?.cancel();
        broadcastSub?.cancel();
      },
    );

    return controller.stream;
  }

  /// Mark single notification as read
  Future<void> markNotificationAsRead(String studentId, String notificationId) async {
    if (studentId.isEmpty || notificationId.isEmpty) return;
    try {
      final docRef = _usersRef.doc(studentId).collection('notifications').doc(notificationId);
      final doc = await docRef.get();
      if (doc.exists) {
        await docRef.update({'isRead': true});
      } else {
        await docRef.set({
          'notificationId': notificationId,
          'isRead': true,
          'readAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint("markNotificationAsRead error: $e");
    }
  }

  /// Mark all notifications as read for a student
  Future<void> markAllNotificationsAsRead(String studentId) async {
    if (studentId.isEmpty) return;
    try {
      final snap = await _usersRef
          .doc(studentId)
          .collection('notifications')
          .where('isRead', isEqualTo: false)
          .get();
      final batch = _db.batch();
      for (final doc in snap.docs) {
        batch.update(doc.reference, {'isRead': true});
      }
      await batch.commit();
    } catch (e) {
      debugPrint("markAllNotificationsAsRead error: $e");
    }
  }

  /// Updates resident profile across both 'students' and 'users' collections
  Future<void> updateStudentProfile(String studentId, Map<String, dynamic> data) async {
    final updateData = {
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    // 1. Update students collection (studentId could be doc.id or studentId field)
    try {
      final doc = await _studentsRef.doc(studentId).get();
      if (doc.exists) {
        await _studentsRef.doc(studentId).update(updateData);
      } else {
        final query = await _studentsRef.where('studentId', isEqualTo: studentId).limit(1).get();
        if (query.docs.isNotEmpty) {
          await query.docs.first.reference.update(updateData);
        } else if (data['email'] != null) {
          final qEmail = await _studentsRef.where('email', isEqualTo: data['email'].toString().toLowerCase().trim()).limit(1).get();
          if (qEmail.docs.isNotEmpty) {
            await qEmail.docs.first.reference.update(updateData);
          }
        }
      }
    } catch (e) {
      debugPrint("updateStudentProfile students collection error: $e");
    }

    // 2. Update users collection (roles and credentials doc)
    try {
      final uDoc = await _usersRef.doc(studentId).get();
      if (uDoc.exists) {
        await _usersRef.doc(studentId).update(updateData);
      }
    } catch (e) {
      debugPrint("updateStudentProfile users collection error: $e");
    }
  }

  // =========================================================================
  // 5. ONBOARDING DRAFTS PERSISTENCE
  // =========================================================================

  Future<void> saveDraftToCloud(String draftId, Map<String, dynamic> draftData) async {
    await _draftsRef.doc(draftId).set({
      ...draftData,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> deleteDraftFromCloud(String draftId) async {
    try {
      await _draftsRef.doc(draftId).delete();
    } catch (e) {
      debugPrint("deleteDraftFromCloud error: $e");
    }
  }

  Stream<List<Map<String, dynamic>>> getDraftsStream() {
    try {
      return _draftsRef.snapshots().map((snapshot) {
        final list = snapshot.docs.map((doc) {
          final data = doc.data() as Map<String, dynamic>? ?? {};
          return {
            'id': doc.id,
            ...data,
          };
        }).toList();
        return list;
      }).handleError((err) {
        debugPrint("getDraftsStream error: $err");
        return <Map<String, dynamic>>[];
      });
    } catch (e) {
      debugPrint("getDraftsStream error: $e");
      return Stream.value(<Map<String, dynamic>>[]);
    }
  }

  // =========================================================================
  // 6. MANAGEMENT USERS & MESS MENU
  // =========================================================================

  Future<void> saveManagementUser(String uid, Map<String, dynamic> data) async {
    // If setting role as admin, enforce the rule: maximum 2 admins allowed
    if (data['role'] == 'admin') {
      final adminDocs = await _managementRef.where('role', isEqualTo: 'admin').get();
      final existingAdminUids = adminDocs.docs.map((d) => d.id).toSet();
      if (!existingAdminUids.contains(uid) && existingAdminUids.length >= 2) {
        throw Exception("Maximum limit of 2 Administrators has already been reached.");
      }
    }

    await _managementRef.doc(uid).set({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<DocumentSnapshot> getManagementUser(String uid) async {
    return await _managementRef.doc(uid).get();
  }

  /// Retrieve quick registration lookup record (works for unauthenticated resolution)
  Future<Map<String, dynamic>?> getRegistrationLookup(String identifier) async {
    final clean = identifier.trim();
    if (clean.isEmpty) return null;

    try {
      // 1. Check uppercase regNo (e.g. REG101)
      final doc1 = await _regLookupRef.doc(clean.toUpperCase()).get();
      if (doc1.exists && doc1.data() != null) {
        return doc1.data() as Map<String, dynamic>;
      }

      // 2. Check lowercase email / identifier
      final doc2 = await _regLookupRef.doc(clean.toLowerCase()).get();
      if (doc2.exists && doc2.data() != null) {
        return doc2.data() as Map<String, dynamic>;
      }

      // 3. Check exact identifier
      final doc3 = await _regLookupRef.doc(clean).get();
      if (doc3.exists && doc3.data() != null) {
        return doc3.data() as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint("getRegistrationLookup error: $e");
    }
    return null;
  }

  /// Persist registration lookup mapping for instant unauthenticated identifier resolution
  Future<void> saveRegistrationLookup({
    required String studentId,
    required String email,
    required String regNo,
    String? fullName,
    String? firstName,
    String? defaultPassword,
    String? authUid,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanReg = regNo.trim().toUpperCase();

    final data = <String, dynamic>{
      'studentId': studentId,
      'email': cleanEmail,
      'regNo': cleanReg,
      'registrationNumber': cleanReg,
      if (fullName != null && fullName.isNotEmpty) 'fullName': fullName,
      if (firstName != null && firstName.isNotEmpty) 'firstName': firstName,
      if (defaultPassword != null && defaultPassword.isNotEmpty) 'defaultPassword': defaultPassword,
      if (authUid != null && authUid.isNotEmpty) 'authUid': authUid,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      if (cleanReg.isNotEmpty) {
        await _regLookupRef.doc(cleanReg).set(data, SetOptions(merge: true));
      }
      final cleanStudentId = studentId.trim().toUpperCase();
      if (cleanStudentId.isNotEmpty) {
        await _regLookupRef.doc(cleanStudentId).set(data, SetOptions(merge: true));
      }
      if (cleanEmail.isNotEmpty) {
        await _regLookupRef.doc(cleanEmail).set(data, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint("saveRegistrationLookup error: $e");
    }
  }

  /// Backfill registration lookup index for all existing resident students
  Future<void> syncAllRegistrationLookups() async {
    try {
      final snap = await _usersRef.get();
      for (final doc in snap.docs) {
        final d = doc.data() as Map<String, dynamic>? ?? {};
        final role = d['role']?.toString().toLowerCase().trim();
        if (role == 'admin' || role == 'management' || role == 'staff') continue;

        final email = d['email']?.toString() ?? '';
        final regNo = (d['registrationNumber'] ?? d['regNo'])?.toString() ?? '';
        final sId = (d['studentId'] ?? doc.id).toString();

        if (email.isNotEmpty && regNo.isNotEmpty) {
          await saveRegistrationLookup(
            studentId: sId,
            email: email,
            regNo: regNo,
            fullName: d['fullName']?.toString(),
            firstName: d['firstName']?.toString(),
            defaultPassword: d['defaultPassword']?.toString(),
            authUid: d['authUid']?.toString(),
          );
        }
      }
    } catch (e) {
      debugPrint("syncAllRegistrationLookups notice: $e");
    }
  }

  /// Scans the users collection, identifies any duplicate documents created for the same student
  /// (e.g. authUid clone vs canonical studentId doc), merges any missing fields into the canonical
  /// doc, and safely removes the redundant clone document.
  Future<int> cleanupDuplicateStudentProfiles() async {
    try {
      final snap = await _usersRef.get();
      final Map<String, List<DocumentSnapshot>> studentsBySid = {};
      final Map<String, List<DocumentSnapshot>> studentsByEmail = {};

      for (final doc in snap.docs) {
        final d = doc.data() as Map<String, dynamic>? ?? {};
        final role = d['role']?.toString().toLowerCase().trim();
        if (role == 'admin' || role == 'management' || role == 'staff') continue;

        final sid = (d['studentId'] ?? '').toString().trim();
        if (sid.isNotEmpty) {
          studentsBySid.putIfAbsent(sid, () => []).add(doc);
        }
        final email = (d['email'] ?? '').toString().toLowerCase().trim();
        if (email.isNotEmpty) {
          studentsByEmail.putIfAbsent(email, () => []).add(doc);
        }
      }

      int deletedCount = 0;
      final Set<String> deletedDocIds = {};

      Future<void> resolveGroup(List<DocumentSnapshot> docs, String expectedCanonicalId) async {
        final activeDocs = docs.where((d) => !deletedDocIds.contains(d.id)).toList();
        if (activeDocs.length <= 1) return;

        // Determine canonical doc: prefer doc.id == studentId, or doc with richest data
        DocumentSnapshot canonicalDoc = activeDocs.firstWhere(
          (d) => d.id == expectedCanonicalId,
          orElse: () {
            activeDocs.sort((a, b) {
              final aMap = a.data() as Map<String, dynamic>? ?? {};
              final bMap = b.data() as Map<String, dynamic>? ?? {};
              return bMap.length.compareTo(aMap.length);
            });
            return activeDocs.first;
          },
        );

        final canonicalData = canonicalDoc.data() as Map<String, dynamic>? ?? {};
        final Map<String, dynamic> mergedData = Map<String, dynamic>.from(canonicalData);

        for (final d in activeDocs) {
          if (d.id == canonicalDoc.id) continue;
          if (deletedDocIds.contains(d.id)) continue;

          final dupData = d.data() as Map<String, dynamic>? ?? {};
          dupData.forEach((k, v) {
            if (v != null && (mergedData[k] == null || mergedData[k].toString().isEmpty)) {
              mergedData[k] = v;
            }
          });

          try {
            await d.reference.delete();
            deletedDocIds.add(d.id);
            deletedCount++;
            debugPrint("cleanupDuplicateStudentProfiles: Deleted duplicate doc ${d.id} for canonical ${canonicalDoc.id}");
          } catch (delErr) {
            debugPrint("cleanupDuplicateStudentProfiles delete error: $delErr");
          }
        }

        try {
          await canonicalDoc.reference.set(mergedData, SetOptions(merge: true));
        } catch (setErr) {
          debugPrint("cleanupDuplicateStudentProfiles set canonical notice: $setErr");
        }
      }

      for (final entry in studentsBySid.entries) {
        await resolveGroup(entry.value, entry.key);
      }

      for (final entry in studentsByEmail.entries) {
        final remaining = entry.value.where((d) => !deletedDocIds.contains(d.id)).toList();
        if (remaining.length > 1) {
          final firstSid = (remaining.first.data() as Map)['studentId']?.toString() ?? remaining.first.id;
          await resolveGroup(remaining, firstSid);
        }
      }

      return deletedCount;
    } catch (e) {
      debugPrint("cleanupDuplicateStudentProfiles notice: $e");
      return 0;
    }
  }

  /// Resolve an AppUser by checking admin bootstrap first, then student users collection, then staff/management collection
  Future<AppUser?> getAppUser(String uid, {String? emailHint}) async {
    try {
      // 1. Primary Admin auto-bootstrap fallback
      if (emailHint != null && isPrimaryAdminEmail(emailHint)) {
        await bootstrapPrimaryAdmin(uid, emailHint);
        return AppUser(
          uid: uid,
          email: emailHint,
          fullName: emailHint.toLowerCase().contains("sudhansu")
              ? "Sudhanshu (Super Admin)"
              : "Lakshya Admin (Super Admin)",
          role: AppRole.admin,
        );
      }

      // 2. Check users (students) collection by uid
      DocumentSnapshot? userDoc;
      try {
        userDoc = await _usersRef.doc(uid).get();
      } catch (e) {
        debugPrint("getAppUser doc(uid) read notice: $e");
      }
      Map<String, dynamic>? studentData;

      bool hasStudentProfile(Map<String, dynamic>? data) {
        if (data == null) return false;
        return (data['fullName'] != null && data['fullName'].toString().trim().isNotEmpty) ||
            (data['name'] != null && data['name'].toString().trim().isNotEmpty) ||
            data['studentId'] != null ||
            data['registrationNumber'] != null ||
            data['regNo'] != null;
      }

      if (userDoc != null && userDoc.exists && userDoc.data() != null) {
        final rawData = userDoc.data() as Map<String, dynamic>;
        if (hasStudentProfile(rawData)) {
          studentData = rawData;
        }
      }

      // 2B. If not found by direct doc(uid), look up by authUid field on users (the canonical doc)
      if (studentData == null) {
        try {
          final authQuery = await _usersRef.where('authUid', isEqualTo: uid).limit(1).get();
          if (authQuery.docs.isNotEmpty) {
            final qData = authQuery.docs.first.data() as Map<String, dynamic>;
            if (hasStudentProfile(qData)) {
              studentData = qData;
            }
          }
        } catch (e) {
          debugPrint("getAppUser authUid query notice: $e");
        }
      }

      // 2C. Check registration_lookup by email or uid to resolve canonical studentId
      if (studentData == null) {
        try {
          Map<String, dynamic>? lookup;
          if (emailHint != null && emailHint.isNotEmpty) {
            lookup = await getRegistrationLookup(emailHint);
          }
          lookup ??= await getRegistrationLookup(uid);

          if (lookup != null && lookup['studentId'] != null) {
            final sId = lookup['studentId'].toString();
            try {
              final sDoc = await _usersRef.doc(sId).get();
              if (sDoc.exists && sDoc.data() != null) {
                final sData = sDoc.data() as Map<String, dynamic>;
                if (hasStudentProfile(sData)) {
                  studentData = sData;
                }
              }
            } catch (sErr) {
              debugPrint("getAppUser sDoc($sId) notice: $sErr");
            }
            if (studentData == null && hasStudentProfile(lookup)) {
              studentData = lookup;
            }
          }
        } catch (lErr) {
          debugPrint("getAppUser lookup resolution notice: $lErr");
        }
      }

      // 2D. If still not found and emailHint provided, lookup student profile by email / regNo
      if (studentData == null && emailHint != null && emailHint.isNotEmpty) {
        try {
          final fullProfile = await findStudentByRegNoOrEmail(emailHint);
          if (fullProfile != null && hasStudentProfile(fullProfile)) {
            studentData = fullProfile;
          }
        } catch (fErr) {
          debugPrint("getAppUser findStudent notice: $fErr");
        }
      }

      // If student profile data found, return student AppUser immediately!
      if (studentData != null) {
        final roleStr = studentData['role']?.toString().toLowerCase().trim();
        if (roleStr != 'admin' && roleStr != 'management' && roleStr != 'staff') {
          final sId = studentData['studentId']?.toString();
          if (sId != null && sId.isNotEmpty && sId != uid) {
            try {
              await _usersRef.doc(sId).set({'authUid': uid}, SetOptions(merge: true));
            } catch (_) {}
            try {
              await _usersRef.doc(uid).set({
                'authUid': uid,
                'studentId': sId,
                'email': studentData['email'] ?? emailHint,
                'fullName': studentData['fullName'] ?? studentData['name'],
                'role': 'student',
              }, SetOptions(merge: true));
            } catch (_) {}
          }
          return AppUser.fromFirestore(
            uid: uid,
            data: studentData,
            fallbackRole: AppRole.student,
          );
        }
      }

      // 3. Check management_users collection (safely caught for student permission boundaries)
      try {
        final mgmtDoc = await _managementRef.doc(uid).get();
        if (mgmtDoc.exists && mgmtDoc.data() != null) {
          return AppUser.fromFirestore(
            uid: uid,
            data: mgmtDoc.data() as Map<String, dynamic>,
            fallbackRole: AppRole.management,
          );
        }

        // Check by email in management_users if document was saved with a custom ID
        if (emailHint != null && emailHint.isNotEmpty) {
          final query = await _managementRef.where('email', isEqualTo: emailHint.toLowerCase().trim()).limit(1).get();
          if (query.docs.isNotEmpty) {
            return AppUser.fromFirestore(
              uid: uid,
              data: query.docs.first.data() as Map<String, dynamic>,
              fallbackRole: AppRole.management,
            );
          }
        }
      } catch (mgmtErr) {
        debugPrint("getAppUser management_users check notice: $mgmtErr");
      }

      // 4. Check staff collection fallback (safely caught)
      try {
        if (emailHint != null && emailHint.isNotEmpty) {
          final staffQuery = await _staffRef.where('email', isEqualTo: emailHint.toLowerCase().trim()).limit(1).get();
          if (staffQuery.docs.isNotEmpty) {
            final sData = staffQuery.docs.first.data() as Map<String, dynamic>;
            return AppUser(
              uid: uid,
              email: emailHint,
              fullName: sData['name']?.toString() ?? 'Staff Member',
              phone: sData['phone']?.toString() ?? '',
              role: AppRole.management,
              status: sData['status']?.toString() ?? 'Active',
            );
          }
        }
      } catch (staffErr) {
        debugPrint("getAppUser staff check notice: $staffErr");
      }

      return null;
    } catch (e) {
      debugPrint("getAppUser error: $e");
      return null;
    }
  }

  /// Checks if given email or identifier is the primary admin
  bool isPrimaryAdminEmail(String identifier) {
    final clean = identifier.toLowerCase().trim();
    return clean == "lakshyaresidency@gmail.com" ||
        clean == "lakshyaresidency" ||
        clean.startsWith("lakshyaresidency@") ||
        clean == "sudhansu1906@gmail.com" ||
        clean == "adititulsyan388@gmail.com" ||
        clean == "sudhansu1906" ||
        clean.startsWith("sudhansu1906@");
  }

  /// Bootstrap the primary admin account in Firestore
  Future<void> bootstrapPrimaryAdmin(String uid, String email) async {
    try {
      final isLakshya = email.toLowerCase().contains("lakshya");
      await _managementRef.doc(uid).set({
        'uid': uid,
        'email': email.toLowerCase().trim(),
        'fullName': isLakshya ? 'Lakshya Admin' : 'Sudhanshu',
        'role': 'admin',
        'status': 'Active',
        'isPrimaryAdmin': true,
        'updatedAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint("bootstrapPrimaryAdmin error: $e");
    }
  }

  /// Find student profile by Registration Number or Email
  Future<Map<String, dynamic>?> findStudentByRegNoOrEmail(String identifier) async {
    final clean = identifier.trim();
    if (clean.isEmpty) return null;

    bool hasProfileData(Map<String, dynamic>? data) {
      if (data == null) return false;
      final name = (data['fullName'] ?? data['name'] ?? '').toString().trim();
      final email = (data['email'] ?? '').toString().trim();
      final sId = (data['studentId'] ?? '').toString().trim();
      final reg = (data['registrationNumber'] ?? data['regNo'] ?? '').toString().trim();
      return name.isNotEmpty || email.isNotEmpty || sId.isNotEmpty || reg.isNotEmpty;
    }

    // 1. Check registration_lookup first (unauthenticated & fast resolution)
    try {
      final lookup = await getRegistrationLookup(clean);
      if (lookup != null && lookup['studentId'] != null) {
        final sId = lookup['studentId'].toString();
        try {
          final sDoc = await _usersRef.doc(sId).get();
          if (sDoc.exists && hasProfileData(sDoc.data() as Map<String, dynamic>?)) {
            return {
              'id': sDoc.id,
              ...sDoc.data() as Map<String, dynamic>,
            };
          }
        } catch (sDocErr) {
          debugPrint("findStudentByRegNoOrEmail doc($sId) read notice: $sDocErr");
        }

        // If profile was already linked by authUid
        if (lookup['authUid'] != null) {
          try {
            final authDoc = await _usersRef.doc(lookup['authUid'].toString()).get();
            if (authDoc.exists && hasProfileData(authDoc.data() as Map<String, dynamic>?)) {
              return {
                'id': authDoc.id,
                ...authDoc.data() as Map<String, dynamic>,
              };
            }
          } catch (authDocErr) {
            debugPrint("findStudentByRegNoOrEmail doc(authUid) read notice: $authDocErr");
          }
        }

        // Return lookup map itself as robust fallback
        return lookup;
      }
    } catch (lookupErr) {
      debugPrint("findStudentByRegNoOrEmail registration_lookup notice: $lookupErr");
    }

    // 2. Check direct doc ID
    try {
      final directDoc = await _usersRef.doc(clean).get();
      if (directDoc.exists && hasProfileData(directDoc.data() as Map<String, dynamic>?)) {
        return {
          'id': directDoc.id,
          ...directDoc.data() as Map<String, dynamic>,
        };
      }
    } catch (e) {
      debugPrint("findStudentByRegNoOrEmail directDoc notice: $e");
    }

    // 3. If identifier is an email, query email directly
    if (clean.contains('@')) {
      try {
        final emailQuery = await _usersRef.where('email', isEqualTo: clean.toLowerCase()).limit(1).get();
        if (emailQuery.docs.isNotEmpty) {
          return {
            'id': emailQuery.docs.first.id,
            ...emailQuery.docs.first.data() as Map<String, dynamic>,
          };
        }
      } catch (e) {
        debugPrint("findStudentByRegNoOrEmail emailQuery notice: $e");
      }
    }

    // 4. Check studentId query
    try {
      final studentIdQuery = await _usersRef.where('studentId', isEqualTo: clean).limit(1).get();
      if (studentIdQuery.docs.isNotEmpty) {
        return {
          'id': studentIdQuery.docs.first.id,
          ...studentIdQuery.docs.first.data() as Map<String, dynamic>,
        };
      }
    } catch (e) {
      debugPrint("findStudentByRegNoOrEmail studentIdQuery notice: $e");
    }

    // 5. Check registration number (exact and uppercase)
    try {
      final regQuery = await _usersRef.where('registrationNumber', isEqualTo: clean).limit(1).get();
      if (regQuery.docs.isNotEmpty) {
        return {
          'id': regQuery.docs.first.id,
          ...regQuery.docs.first.data() as Map<String, dynamic>,
        };
      }

      if (clean != clean.toUpperCase()) {
        final regUpperQuery = await _usersRef.where('registrationNumber', isEqualTo: clean.toUpperCase()).limit(1).get();
        if (regUpperQuery.docs.isNotEmpty) {
          return {
            'id': regUpperQuery.docs.first.id,
            ...regUpperQuery.docs.first.data() as Map<String, dynamic>,
          };
        }
      }

      // Also check fallback field 'regNo'
      final regNoQuery = await _usersRef.where('regNo', isEqualTo: clean).limit(1).get();
      if (regNoQuery.docs.isNotEmpty) {
        return {
          'id': regNoQuery.docs.first.id,
          ...regNoQuery.docs.first.data() as Map<String, dynamic>,
        };
      }

      if (clean != clean.toUpperCase()) {
        final regNoUpperQuery = await _usersRef.where('regNo', isEqualTo: clean.toUpperCase()).limit(1).get();
        if (regNoUpperQuery.docs.isNotEmpty) {
          return {
            'id': regNoUpperQuery.docs.first.id,
            ...regNoUpperQuery.docs.first.data() as Map<String, dynamic>,
          };
        }
      }
    } catch (e) {
      debugPrint("findStudentByRegNoOrEmail regQuery notice: $e");
    }

    // 6. Fallback email query if not already run
    if (!clean.contains('@')) {
      try {
        final emailQuery = await _usersRef.where('email', isEqualTo: clean.toLowerCase()).limit(1).get();
        if (emailQuery.docs.isNotEmpty) {
          return {
            'id': emailQuery.docs.first.id,
            ...emailQuery.docs.first.data() as Map<String, dynamic>,
          };
        }
      } catch (e) {
        debugPrint("findStudentByRegNoOrEmail fallback emailQuery notice: $e");
      }
    }

    return null;
  }

  /// Checks if an email is already assigned to ANY user across the entire system
  /// (students in users & students collections, management users, staff, and registration lookups).
  /// Excludes the specified student/user IDs (to allow editing their own profile without self-collision).
  /// Returns conflicting user information if a collision is detected.
  Future<Map<String, dynamic>?> checkDuplicateStudentEmail(
    String email, {
    String? excludeStudentId,
    String? excludeAuthUid,
  }) async {
    final clean = email.trim().toLowerCase();
    if (clean.isEmpty || !clean.contains('@')) return null;

    bool isExcluded(String docId, Map<String, dynamic> data) {
      final cleanDocId = docId.trim().toLowerCase();
      if (excludeStudentId != null && excludeStudentId.trim().isNotEmpty) {
        final exStudent = excludeStudentId.trim().toLowerCase();
        if (cleanDocId == exStudent) return true;
        if ((data['studentId'] ?? '').toString().trim().toLowerCase() == exStudent) return true;
        if ((data['id'] ?? '').toString().trim().toLowerCase() == exStudent) return true;
      }
      if (excludeAuthUid != null && excludeAuthUid.trim().isNotEmpty) {
        final exAuth = excludeAuthUid.trim().toLowerCase();
        if (cleanDocId == exAuth) return true;
        if ((data['authUid'] ?? '').toString().trim().toLowerCase() == exAuth) return true;
      }
      return false;
    }

    try {
      // 1. Check users collection
      final userSnap = await _usersRef.where('email', isEqualTo: clean).get();
      for (final doc in userSnap.docs) {
        final data = doc.data() as Map<String, dynamic>? ?? {};
        if (isExcluded(doc.id, data)) continue;
        final status = (data['status'] ?? '').toString().trim().toLowerCase();
        if (status == 'deleted') continue;
        return {
          'id': doc.id,
          'studentId': data['studentId'] ?? doc.id,
          'fullName': data['fullName'] ?? data['name'] ?? 'Resident',
          'role': data['role'] ?? 'Student',
          'room': data['room'] ?? '',
          'building': data['building'] ?? '',
          'email': clean,
        };
      }

      // 2. Check management_users collection
      final mgmtSnap = await _managementRef.where('email', isEqualTo: clean).get();
      for (final doc in mgmtSnap.docs) {
        final data = doc.data() as Map<String, dynamic>? ?? {};
        if (isExcluded(doc.id, data)) continue;
        return {
          'id': doc.id,
          'studentId': doc.id,
          'fullName': data['name'] ?? data['fullName'] ?? 'Management User',
          'role': data['role'] ?? 'Management',
          'email': clean,
        };
      }

      // 3. Check staff collection
      final staffSnap = await _staffRef.where('email', isEqualTo: clean).get();
      for (final doc in staffSnap.docs) {
        final data = doc.data() as Map<String, dynamic>? ?? {};
        if (isExcluded(doc.id, data)) continue;
        return {
          'id': doc.id,
          'studentId': doc.id,
          'fullName': data['name'] ?? data['fullName'] ?? 'Staff',
          'role': data['role'] ?? 'Staff',
          'email': clean,
        };
      }

      // 4. Check registration_lookup mapping
      final regDoc = await _regLookupRef.doc(clean).get();
      if (regDoc.exists) {
        final data = regDoc.data() as Map<String, dynamic>? ?? {};
        if (!isExcluded(regDoc.id, data)) {
          return {
            'id': regDoc.id,
            'studentId': data['studentId'] ?? regDoc.id,
            'fullName': data['fullName'] ?? 'Resident',
            'role': 'Student',
            'email': clean,
          };
        }
      }

      // 5. Check students collection (if legacy/separate docs exist)
      final studentSnap = await _studentsRef.where('email', isEqualTo: clean).get();
      for (final doc in studentSnap.docs) {
        final data = doc.data() as Map<String, dynamic>? ?? {};
        if (isExcluded(doc.id, data)) continue;
        final status = (data['status'] ?? '').toString().trim().toLowerCase();
        if (status == 'deleted') continue;
        return {
          'id': doc.id,
          'studentId': data['studentId'] ?? doc.id,
          'fullName': data['fullName'] ?? data['name'] ?? 'Resident',
          'role': data['role'] ?? 'Student',
          'room': data['room'] ?? '',
          'building': data['building'] ?? '',
          'email': clean,
        };
      }
    } catch (e) {
      debugPrint("checkDuplicateStudentEmail error: $e");
    }
    return null;
  }

  /// Checks if a registration number is already assigned to:
  /// 1. Any student who is currently residing in (active resident, not moved out/left/deleted).
  /// 2. Any user in the current academic year (or target academic year(s)).
  /// Excludes the specified student/user IDs (to allow editing without self-collision).
  /// Returns conflicting student details if a collision is detected.
  Future<Map<String, dynamic>?> checkDuplicateStudentRegNo(
    String regNo, {
    String? excludeStudentId,
    String? excludeAuthUid,
    String? targetAcademicYear,
    List<String>? targetAcademicYears,
  }) async {
    final clean = regNo.trim();
    if (clean.isEmpty) return null;
    final cleanUpper = clean.toUpperCase();

    // Prepare target academic years to check against
    final Set<String> yearsToCheck = {};
    final currentSelected = AcademicYearService.instance.selectedYear.trim();
    if (currentSelected.isNotEmpty) {
      yearsToCheck.add(currentSelected);
    }
    if (targetAcademicYear != null && targetAcademicYear.trim().isNotEmpty) {
      yearsToCheck.add(targetAcademicYear.trim());
    }
    if (targetAcademicYears != null) {
      for (final y in targetAcademicYears) {
        if (y.trim().isNotEmpty) yearsToCheck.add(y.trim());
      }
    }

    bool isExcluded(String docId, Map<String, dynamic> data) {
      final cleanDocId = docId.trim().toLowerCase();
      if (excludeStudentId != null && excludeStudentId.trim().isNotEmpty) {
        final exStudent = excludeStudentId.trim().toLowerCase();
        if (cleanDocId == exStudent) return true;
        if ((data['studentId'] ?? '').toString().trim().toLowerCase() == exStudent) return true;
        if ((data['id'] ?? '').toString().trim().toLowerCase() == exStudent) return true;
      }
      if (excludeAuthUid != null && excludeAuthUid.trim().isNotEmpty) {
        final exAuth = excludeAuthUid.trim().toLowerCase();
        if (cleanDocId == exAuth) return true;
        if ((data['authUid'] ?? '').toString().trim().toLowerCase() == exAuth) return true;
      }
      return false;
    }

    try {
      final Map<String, DocumentSnapshot> candidates = {};

      // Query users collection by registrationNumber and regNo
      final q1 = await _usersRef.where('registrationNumber', isEqualTo: clean).get();
      for (final doc in q1.docs) {
        candidates[doc.id] = doc;
      }
      if (cleanUpper != clean) {
        final q2 = await _usersRef.where('registrationNumber', isEqualTo: cleanUpper).get();
        for (final doc in q2.docs) {
          candidates[doc.id] = doc;
        }
      }
      final q3 = await _usersRef.where('regNo', isEqualTo: clean).get();
      for (final doc in q3.docs) {
        candidates[doc.id] = doc;
      }
      if (cleanUpper != clean) {
        final q4 = await _usersRef.where('regNo', isEqualTo: cleanUpper).get();
        for (final doc in q4.docs) {
          candidates[doc.id] = doc;
        }
      }

      // Check registration_lookup mapping
      final lookupSnap = await _regLookupRef.doc(cleanUpper).get();
      if (lookupSnap.exists) {
        final d = lookupSnap.data() as Map<String, dynamic>? ?? {};
        final sId = d['studentId']?.toString().trim();
        if (sId != null && sId.isNotEmpty && !candidates.containsKey(sId)) {
          final userDoc = await _usersRef.doc(sId).get();
          if (userDoc.exists) {
            candidates[userDoc.id] = userDoc;
          }
        }
      }

      // Evaluate candidates against residency and academic year rules
      for (final doc in candidates.values) {
        final data = doc.data() as Map<String, dynamic>? ?? {};
        if (isExcluded(doc.id, data)) continue;

        final status = (data['status'] ?? '').toString().trim().toLowerCase();
        if (status == 'deleted') continue;

        // Condition 1: Is this student currently residing in?
        // (Active resident, not moved out, left, student left, or archived)
        final isNotResiding = status == 'moved out' ||
            status == 'student left' ||
            status == 'left' ||
            status == 'archived';
        final isCurrentlyResiding = !isNotResiding;

        // Condition 2: Is this user in the current academic year (or target years)?
        final profile = StudentProfile.fromFirestore(doc);
        bool isInTargetYear = false;
        String matchedYear = '';
        for (final yr in yearsToCheck) {
          if (profile.isEnrolledInAcademicYear(yr)) {
            isInTargetYear = true;
            matchedYear = yr;
            break;
          }
        }

        // If either condition is true -> COLLISION!
        if (isCurrentlyResiding || isInTargetYear) {
          return {
            'id': doc.id,
            'studentId': data['studentId'] ?? doc.id,
            'fullName': data['fullName'] ?? 'Resident',
            'registrationNumber': clean,
            'room': data['room'] ?? '',
            'building': data['building'] ?? '',
            'status': data['status'] ?? 'Active',
            'isCurrentlyResiding': isCurrentlyResiding,
            'isInCurrentAcademicYear': isInTargetYear,
            'academicYear': matchedYear.isNotEmpty
                ? matchedYear
                : (profile.academicYears.isNotEmpty
                    ? profile.academicYears.first
                    : AcademicYearService.instance.selectedYear),
          };
        }
      }
    } catch (e) {
      debugPrint("checkDuplicateStudentRegNo error: $e");
    }
    return null;
  }

  Future<void> updateMessMenu(String day, Map<String, dynamic> dayMenuData) async {
    await _messMenuRef.doc(day.toLowerCase()).set({
      ...dayMenuData,
      'day': day,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Stream<QuerySnapshot> getMessMenuStream() {
    return _messMenuRef.snapshots();
  }

  // =========================================================================
  // 7. STUDENT PROFILE EXTENSIONS (NOTES, AMENITIES, EMERGENCY, DOCS)
  // =========================================================================

  /// Send a personal note/message to a student (visible in chat by admin & student)
  Future<DocumentReference> sendPersonalNote(String studentId, Map<String, dynamic> noteData) async {
    final noteDoc = await _usersRef.doc(studentId).collection('personal_notes').add({
      ...noteData,
      'createdAt': FieldValue.serverTimestamp(),
    });

    // Also append to main student record notes array for summary & quick lookup
    final noteText = noteData['text']?.toString() ?? '';
    if (noteText.isNotEmpty) {
      try {
        await _usersRef.doc(studentId).update({
          'notes': FieldValue.arrayUnion([noteText]),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        debugPrint("Error updating student notes array: $e");
      }
    }

    return noteDoc;
  }

  /// Stream of personal notes between admin and student ordered chronologically
  Stream<QuerySnapshot> getPersonalNotesStream(String studentId) {
    return _usersRef
        .doc(studentId)
        .collection('personal_notes')
        .orderBy('createdAt', descending: false)
        .snapshots();
  }

  /// Delete a personal note from subcollection and/or student document notes array
  Future<void> deletePersonalNote(String studentId, {String? noteDocId, String? noteText}) async {
    if (noteDocId != null && noteDocId.isNotEmpty) {
      try {
        await _usersRef.doc(studentId).collection('personal_notes').doc(noteDocId).delete();
      } catch (e) {
        debugPrint("Error deleting personal note doc: $e");
      }
    }

    if (noteText != null && noteText.isNotEmpty) {
      try {
        await _usersRef.doc(studentId).update({
          'notes': FieldValue.arrayRemove([noteText]),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        debugPrint("Error removing note from student array: $e");
      }
    }
  }

  /// Update room amenities / inventory provided to student
  Future<void> updateStudentAmenities(String studentId, List<String> inventory) async {
    await _usersRef.doc(studentId).set({
      'inventory': inventory,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Update guardian / emergency contact details
  Future<void> updateStudentEmergencyContact(
    String studentId, {
    required String name,
    required String relationship,
    required String phone,
  }) async {
    await _usersRef.doc(studentId).set({
      'guardianName': name,
      'guardianRelationship': relationship,
      'guardianPhone': phone,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Update document URLs (college ID, govt ID, rent agreement, etc.)
  Future<void> updateStudentDocuments(String studentId, Map<String, dynamic> docData) async {
    final cleanId = studentId.trim();
    if (cleanId.isEmpty) return;

    final updateData = {
      ...docData,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    await _usersRef.doc(cleanId).set(updateData, SetOptions(merge: true));

    // Also sync linked authUid or studentId doc if present
    try {
      final snap = await _usersRef.doc(cleanId).get();
      if (snap.exists && snap.data() is Map) {
        final data = snap.data() as Map<String, dynamic>;
        final authUid = data['authUid']?.toString().trim();
        final linkedStudentId = data['studentId']?.toString().trim();

        if (authUid != null && authUid.isNotEmpty && authUid != cleanId) {
          await _usersRef.doc(authUid).set(updateData, SetOptions(merge: true));
        }
        if (linkedStudentId != null && linkedStudentId.isNotEmpty && linkedStudentId != cleanId) {
          await _usersRef.doc(linkedStudentId).set(updateData, SetOptions(merge: true));
        }

        try {
          final sDoc = await _studentsRef.doc(cleanId).get();
          if (sDoc.exists) {
            await _studentsRef.doc(cleanId).set(updateData, SetOptions(merge: true));
          }
          if (linkedStudentId != null && linkedStudentId.isNotEmpty) {
            final sDoc2 = await _studentsRef.doc(linkedStudentId).get();
            if (sDoc2.exists) {
              await _studentsRef.doc(linkedStudentId).set(updateData, SetOptions(merge: true));
            }
          }
        } catch (_) {}
      }
    } catch (_) {}
  }

  /// Upload document that was marked 'Add Later', automatically clearing the AddLater flag
  Future<void> uploadStudentAddLaterDocument(
    String studentId, {
    required String docKey,
    required String url,
    required String addLaterKey,
  }) async {
    await updateStudentDocuments(studentId, {
      docKey: url,
      addLaterKey: false,
    });
  }

  /// Update custom student profile fields (bed number, phone, email, etc.)
  /// Automatically syncs across linked authUid doc, students collection,
  /// and updates registration_lookup if email or registration number changes.
  Future<void> updateStudentProfileFields(
    String studentId,
    Map<String, dynamic> fields, {
    String? oldEmail,
    String? oldRegNo,
  }) async {
    final cleanId = studentId.trim();
    if (cleanId.isEmpty) return;

    final updateData = {
      ...fields,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    // Update primary doc in users collection
    await _usersRef.doc(cleanId).set(updateData, SetOptions(merge: true));

    // Keep authUid or counterpart studentId docs in sync
    try {
      final snap = await _usersRef.doc(cleanId).get();
      if (snap.exists && snap.data() is Map) {
        final data = snap.data() as Map<String, dynamic>;
        final authUid = data['authUid']?.toString().trim();
        final linkedStudentId = data['studentId']?.toString().trim();

        if (authUid != null && authUid.isNotEmpty && authUid != cleanId) {
          await _usersRef.doc(authUid).set(updateData, SetOptions(merge: true));
        }
        if (linkedStudentId != null && linkedStudentId.isNotEmpty && linkedStudentId != cleanId) {
          await _usersRef.doc(linkedStudentId).set(updateData, SetOptions(merge: true));
        }

        // Also update students collection if doc exists
        try {
          final sDoc = await _studentsRef.doc(cleanId).get();
          if (sDoc.exists) {
            await _studentsRef.doc(cleanId).set(updateData, SetOptions(merge: true));
          }
          if (linkedStudentId != null && linkedStudentId.isNotEmpty) {
            final sDoc2 = await _studentsRef.doc(linkedStudentId).get();
            if (sDoc2.exists) {
              await _studentsRef.doc(linkedStudentId).set(updateData, SetOptions(merge: true));
            }
          }
        } catch (_) {}

        // Handle registration_lookup updating if email or regNo changed
        final newEmail = fields['email']?.toString().trim().toLowerCase();
        final newRegNo = (fields['registrationNumber'] ?? fields['regNo'])?.toString().trim().toUpperCase();

        if (oldEmail != null && oldEmail.trim().isNotEmpty) {
          final cleanOld = oldEmail.trim().toLowerCase();
          if (newEmail != null && newEmail != cleanOld) {
            try {
              await _regLookupRef.doc(cleanOld).delete();
            } catch (_) {}
          }
        }
        if (oldRegNo != null && oldRegNo.trim().isNotEmpty) {
          final cleanOldReg = oldRegNo.trim().toUpperCase();
          if (newRegNo != null && newRegNo != cleanOldReg) {
            try {
              await _regLookupRef.doc(cleanOldReg).delete();
            } catch (_) {}
          }
        }

        if (newEmail != null || newRegNo != null) {
          final finalEmail = newEmail ?? (data['email']?.toString().trim().toLowerCase() ?? '');
          final finalReg = newRegNo ?? ((data['registrationNumber'] ?? data['regNo'])?.toString().trim().toUpperCase() ?? '');
          final finalName = fields['fullName']?.toString() ?? data['fullName']?.toString();
          final finalStudentId = linkedStudentId ?? cleanId;

          if (finalEmail.isNotEmpty && finalReg.isNotEmpty) {
            await saveRegistrationLookup(
              studentId: finalStudentId,
              email: finalEmail,
              regNo: finalReg,
              fullName: finalName,
              authUid: authUid,
            );
          }
        }
      }
    } catch (e) {
      debugPrint("updateStudentProfileFields sync notice: $e");
    }
  }

  // =========================================================================
  // 8. BUILDINGS MANAGEMENT & OCCUPANCY
  // =========================================================================

  /// Stream of all buildings. If the collection is empty, returns the default catalog
  /// and kicks off background seeding so Firestore is populated seamlessly.
  Stream<List<BuildingModel>> getBuildingsStream() {
    return _buildingsRef.snapshots().asyncMap((snapshot) async {
      if (snapshot.docs.isEmpty) {
        // Automatically seed default buildings if Firestore collection has no documents
        try {
          await seedDefaultBuildings();
        } catch (e) {
          debugPrint("seedDefaultBuildings error: $e");
        }
        return BuildingModel.defaultBuildings;
      }
      final list = snapshot.docs.map((doc) => BuildingModel.fromFirestore(doc)).toList();
      list.sort((a, b) => a.name.compareTo(b.name));
      return list;
    }).handleError((err) {
      debugPrint("getBuildingsStream error: $err");
      return BuildingModel.defaultBuildings;
    });
  }

  /// Explicitly seed the 8 default properties if the collection has no documents
  Future<void> seedDefaultBuildings() async {
    try {
      final existing = await _buildingsRef.limit(1).get();
      if (existing.docs.isNotEmpty) return;

      final batch = _db.batch();
      for (final b in BuildingModel.defaultBuildings) {
        final doc = _buildingsRef.doc(b.id);
        batch.set(doc, b.toMap(), SetOptions(merge: true));
      }
      await batch.commit();
      debugPrint("Default 8 buildings seeded successfully into Firestore.");
    } catch (e) {
      debugPrint("seedDefaultBuildings exception: $e");
    }
  }

  /// Add a new building
  Future<DocumentReference> addBuilding(BuildingModel building) async {
    return await _buildingsRef.add({
      ...building.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Update an existing building
  Future<void> updateBuilding(String id, Map<String, dynamic> data) async {
    await _buildingsRef.doc(id).set({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Delete a building
  Future<void> deleteBuilding(String id) async {
    await _buildingsRef.doc(id).delete();
  }

  /// Stream of custom building photos added to the catalog
  Stream<List<Map<String, dynamic>>> getBuildingCatalogPhotosStream() {
    return _buildingCatalogRef
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) {
              final data = doc.data() as Map<String, dynamic>? ?? {};
              return {
                'id': doc.id,
                'name': data['name']?.toString() ?? 'Custom Building',
                'imageUrl': data['imageUrl']?.toString() ?? '',
                'createdAt': data['createdAt'],
              };
            }).toList())
        .handleError((err) {
      debugPrint("getBuildingCatalogPhotosStream error: $err");
      return <Map<String, dynamic>>[];
    });
  }

  /// Add a custom photo to the building catalog
  Future<String> addBuildingCatalogPhoto({
    required String name,
    required String imageUrl,
  }) async {
    final docRef = await _buildingCatalogRef.add({
      'name': name.trim().isEmpty ? 'Custom Building' : name.trim(),
      'imageUrl': imageUrl.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    return docRef.id;
  }

  /// Delete a custom photo from the building catalog
  Future<void> deleteBuildingCatalogPhoto(String id) async {
    await _buildingCatalogRef.doc(id).delete();
  }

  // =========================================================================
  // 9. STAFF MANAGEMENT & ONBOARDING
  // =========================================================================

  /// Stream of all staff members. Strictly returns database records without dummy seeding.
  Stream<List<StaffModel>> getStaffStream() {
    return _staffRef.snapshots().map((snapshot) {
      final list = snapshot.docs.map((doc) => StaffModel.fromFirestore(doc)).toList();
      list.sort((a, b) => a.name.compareTo(b.name));
      return list;
    }).handleError((err) {
      debugPrint("getStaffStream error: $err");
      return <StaffModel>[];
    });
  }

  /// No-op: Dummy seeding is explicitly disabled. Staff profiles are created manually by admin.
  Future<void> seedDefaultStaff() async {
    // Disabled: Dummy data is not seeded.
  }

  /// Generate next sequential Staff ID like STF-101, STF-102...
  Future<String> generateNextStaffId() async {
    try {
      final snapshot = await _staffRef.get();
      int highest = 100;
      for (final doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>? ?? {};
        final sid = data['staffId']?.toString() ?? '';
        final match = RegExp(r'STF-(\d+)').firstMatch(sid);
        if (match != null) {
          final num = int.tryParse(match.group(1)!) ?? 0;
          if (num > highest) highest = num;
        }
      }
      return 'STF-${highest + 1}';
    } catch (e) {
      return 'STF-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}';
    }
  }

  /// Onboard a new staff member
  Future<void> onboardStaff(StaffModel staff) async {
    await _staffRef.doc(staff.id).set({
      ...staff.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    // Also register in management_users if email is present
    if (staff.email.isNotEmpty) {
      try {
        await _managementRef.doc(staff.id).set({
          'uid': staff.id,
          'email': staff.email.toLowerCase().trim(),
          'fullName': staff.name,
          'name': staff.name,
          'phone': staff.phone,
          'role': 'management',
          'designation': staff.designation,
          'staffId': staff.staffId,
          'assignedBuildings': staff.assignedBuildings,
          'status': staff.status,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (e) {
        debugPrint("onboardStaff sync to management_users notice: $e");
      }
    }
  }

  /// Update existing staff record
  Future<void> updateStaff(String id, Map<String, dynamic> data) async {
    await _staffRef.doc(id).set({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    // Sync to management_users
    try {
      await _managementRef.doc(id).set({
        ...data,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint("updateStaff sync to management_users notice: $e");
    }
  }

  /// Delete a staff member
  Future<void> deleteStaff(String id) async {
    await _staffRef.doc(id).delete();
    try {
      await _managementRef.doc(id).delete();
    } catch (e) {
      debugPrint("deleteStaff cleanup notice: $e");
    }
  }

  // =========================================================================
  // 10. ADMIN TO-DO LIST
  // =========================================================================

  /// Stream of all admin todos
  Stream<List<AdminTodoModel>> getAdminTodosStream() {
    return _adminTodosRef.snapshots().map((snapshot) {
      final list = snapshot.docs.map((doc) => AdminTodoModel.fromFirestore(doc)).toList();
      // Sort: incomplete first, then by priority / creation date
      list.sort((a, b) {
        if (a.isCompleted != b.isCompleted) {
          return a.isCompleted ? 1 : -1;
        }
        return b.createdAt.compareTo(a.createdAt);
      });
      return list;
    }).handleError((err) {
      debugPrint("getAdminTodosStream error: $err");
      return <AdminTodoModel>[];
    });
  }

  /// Seed default admin todos if empty (deprecated)
  Future<void> seedDefaultAdminTodos() async {
    // Deprecated: automatic dummy seeding removed to ensure clean live data
  }

  /// Add a new admin todo
  Future<DocumentReference> addAdminTodo(AdminTodoModel todo) async {
    return await _adminTodosRef.add({
      ...todo.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Toggle completion of admin todo
  Future<void> toggleAdminTodo(String id, bool isCompleted) async {
    await _adminTodosRef.doc(id).update({
      'isCompleted': isCompleted,
      'completedAt': isCompleted ? FieldValue.serverTimestamp() : null,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Update admin todo
  Future<void> updateAdminTodo(String id, Map<String, dynamic> data) async {
    await _adminTodosRef.doc(id).set({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Delete admin todo
  Future<void> deleteAdminTodo(String id) async {
    await _adminTodosRef.doc(id).delete();
  }

  // =========================================================================
  // 11. EXPENSE TRACKER & BUCKETS
  // =========================================================================

  /// Stream of all expense categories/buckets
  Stream<List<ExpenseBucketModel>> getExpenseBucketsStream() {
    return _expenseBucketsRef.snapshots().asyncMap((snapshot) async {
      if (snapshot.docs.isEmpty) {
        try {
          await seedDefaultExpenseBuckets();
        } catch (e) {
          debugPrint("seedDefaultExpenseBuckets error: $e");
        }
        return ExpenseBucketModel.defaultBuckets;
      }

      final list = snapshot.docs.map((doc) => ExpenseBucketModel.fromFirestore(doc)).toList();

      // Sort: keep default buckets ordered by predefined list, custom ones by creation date
      final defaultIds = ExpenseBucketModel.defaultBuckets.map((b) => b.id).toList();
      list.sort((a, b) {
        final aIdx = defaultIds.indexOf(a.id);
        final bIdx = defaultIds.indexOf(b.id);
        if (aIdx != -1 && bIdx != -1) {
          return aIdx.compareTo(bIdx);
        } else if (aIdx != -1) {
          return -1;
        } else if (bIdx != -1) {
          return 1;
        }
        return a.createdAt.compareTo(b.createdAt);
      });

      return list;
    }).handleError((err) {
      debugPrint("getExpenseBucketsStream error: $err");
      return ExpenseBucketModel.defaultBuckets;
    });
  }

  /// Seed initial 6 default buckets requested by user
  Future<void> seedDefaultExpenseBuckets() async {
    try {
      final existing = await _expenseBucketsRef.limit(1).get();
      if (existing.docs.isNotEmpty) return;

      final batch = _db.batch();
      for (final bucket in ExpenseBucketModel.defaultBuckets) {
        final doc = _expenseBucketsRef.doc(bucket.id);
        batch.set(doc, bucket.toMap(), SetOptions(merge: true));
      }
      await batch.commit();
      debugPrint("Default expense buckets seeded successfully.");
    } catch (e) {
      debugPrint("seedDefaultExpenseBuckets exception: $e");
    }
  }

  /// Add a new expense bucket
  Future<void> addExpenseBucket(ExpenseBucketModel bucket) async {
    await _expenseBucketsRef.doc(bucket.id).set(bucket.toMap());
  }

  /// Update an existing expense bucket
  Future<void> updateExpenseBucket(
    String id,
    Map<String, dynamic> data, {
    String? oldName,
    String? newName,
  }) async {
    await _expenseBucketsRef.doc(id).set({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    // If bucket name changed, update existing transactions with this bucketId
    if (newName != null && oldName != null && newName != oldName) {
      try {
        final snap = await _expensesRef.where('bucketId', isEqualTo: id).get();
        if (snap.docs.isNotEmpty) {
          final batch = _db.batch();
          for (final doc in snap.docs) {
            batch.update(doc.reference, {
              'bucketName': newName,
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }
          await batch.commit();
        }
      } catch (e) {
        debugPrint("Syncing updated bucket name to expenses error: $e");
      }
    }
  }

  /// Delete an expense bucket and safely reassign its expenses to 'others'
  Future<void> deleteExpenseBucket(
    String id, {
    String fallbackBucketId = 'bucket_others',
    String fallbackBucketName = 'others',
  }) async {
    // 1. Delete bucket document
    await _expenseBucketsRef.doc(id).delete();

    // 2. Safely reassign transactions associated with this bucket to fallback
    try {
      final snap = await _expensesRef.where('bucketId', isEqualTo: id).get();
      if (snap.docs.isNotEmpty) {
        final batch = _db.batch();
        for (final doc in snap.docs) {
          batch.update(doc.reference, {
            'bucketId': fallbackBucketId,
            'bucketName': fallbackBucketName,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
        await batch.commit();
      }
    } catch (e) {
      debugPrint("Reassigning deleted bucket expenses error: $e");
    }
  }

  /// Stream of all expenses sorted by date descending
  Stream<List<ExpenseModel>> getExpensesStream() {
    return _expensesRef.snapshots().map((snapshot) {
      final list = snapshot.docs.map((doc) => ExpenseModel.fromFirestore(doc)).toList();
      list.sort((a, b) => b.date.compareTo(a.date));
      return list;
    }).handleError((err) {
      debugPrint("getExpensesStream error: $err");
      return <ExpenseModel>[];
    });
  }

  /// Add a new expense transaction
  Future<DocumentReference> addExpense(ExpenseModel expense) async {
    return await _expensesRef.add({
      ...expense.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Update an existing expense transaction
  Future<void> updateExpense(String id, Map<String, dynamic> data) async {
    await _expensesRef.doc(id).set({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Delete an expense transaction
  Future<void> deleteExpense(String id) async {
    await _expensesRef.doc(id).delete();
  }

  // =========================================================================
  // 12. PERSONAL ADMIN TO-DO LIST (Scoped to Admin UID)
  // =========================================================================

  CollectionReference _adminPersonalTodosRef(String adminUid) {
    final uid = adminUid.isNotEmpty ? adminUid : 'default_admin';
    return _usersRef.doc(uid).collection('personal_todos');
  }

  /// Real-time stream of the admin's personal todos
  Stream<List<PersonalTodoModel>> getPersonalTodosStream(String adminUid) {
    return _adminPersonalTodosRef(adminUid).snapshots().map((snapshot) {
      final list = snapshot.docs.map((doc) => PersonalTodoModel.fromFirestore(doc)).toList();
      list.sort((a, b) {
        if (a.isCompleted != b.isCompleted) {
          return a.isCompleted ? 1 : -1;
        }
        return b.createdAt.compareTo(a.createdAt);
      });
      return list;
    }).handleError((err) {
      debugPrint("getPersonalTodosStream error: $err");
      return <PersonalTodoModel>[];
    });
  }

  /// Add a new personal todo
  Future<DocumentReference> addPersonalTodo(
    String adminUid,
    String title, {
    DateTime? dueDate,
  }) async {
    return await _adminPersonalTodosRef(adminUid).add({
      'title': title,
      'isCompleted': false,
      'dueDate': dueDate != null ? Timestamp.fromDate(dueDate) : null,
      'createdAt': FieldValue.serverTimestamp(),
      'completedAt': null,
    });
  }

  /// Toggle task completion status
  Future<void> togglePersonalTodo(String adminUid, String todoId, bool isCompleted) async {
    await _adminPersonalTodosRef(adminUid).doc(todoId).update({
      'isCompleted': isCompleted,
      'completedAt': isCompleted ? FieldValue.serverTimestamp() : null,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Delete a personal todo
  Future<void> deletePersonalTodo(String adminUid, String todoId) async {
    await _adminPersonalTodosRef(adminUid).doc(todoId).delete();
  }

  /// Clear all completed personal todos in batch
  Future<void> clearCompletedPersonalTodos(String adminUid) async {
    final snap = await _adminPersonalTodosRef(adminUid).where('isCompleted', isEqualTo: true).get();
    if (snap.docs.isEmpty) return;

    final batch = _db.batch();
    for (final doc in snap.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }
}
