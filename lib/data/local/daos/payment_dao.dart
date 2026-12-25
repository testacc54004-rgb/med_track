import 'package:uuid/uuid.dart';
import '../../models/payment.dart';
import '../app_database.dart';
import 'sale_dao.dart';

class PaymentDao {
  static const _uuid = Uuid();

  static Future<Payment> createPayment({
    required String customerId,
    required int amountPaise,
    required DateTime paymentDate,
    required String method,
    String? note,
  }) async {
    final db = await AppDatabase.instance;
    final now = DateTime.now();
    final receiptNo = await SaleDao.nextReceiptNo(db);

    final payment = Payment(
      id: _uuid.v4(),
      customerId: customerId,
      amountPaise: amountPaise,
      paymentDate: paymentDate,
      method: method,
      note: (note == null || note.trim().isEmpty) ? null : note.trim(),
      receiptNo: receiptNo,
      createdAt: now,
      updatedAt: now,
    );

    await db.insert('payments', payment.toMap());
    return payment;
  }

  static Future<List<Payment>> forCustomer(String customerId) async {
    final db = await AppDatabase.instance;
    final rows = await db.query(
      'payments',
      where: 'customer_id = ? AND deleted_at IS NULL',
      whereArgs: [customerId],
      orderBy: 'payment_date DESC',
    );
    return rows.map(Payment.fromMap).toList();
  }

  static Future<Payment?> getById(String id) async {
    final db = await AppDatabase.instance;
    final rows = await db.query('payments', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Payment.fromMap(rows.first);
  }
}