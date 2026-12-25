import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/models/credit_sale.dart';
import '../data/models/credit_sale_item.dart';
import '../data/models/customer.dart';
import '../data/models/payment.dart';
import '../features/settings/providers/settings_provider.dart';
import '../core/utils/money.dart';

class PdfService {
  PdfService._();

  static Future<Uint8List> generateInvoicePdf({
    required AppSettings settings,
    required Customer customer,
    required CreditSale sale,
    required List<CreditSaleItem> items,
  }) async {
    final doc = pw.Document();
    final dateStr = DateFormat('dd MMM yyyy, hh:mm a').format(sale.saleDate);

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        settings.shopName,
                        style: pw.TextStyle(
                          fontSize: 20,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.green800,
                        ),
                      ),
                      if (settings.shopAddress.isNotEmpty)
                        pw.Text(settings.shopAddress,
                            style: const pw.TextStyle(fontSize: 10)),
                      if (settings.shopPhone.isNotEmpty)
                        pw.Text('Phone: ${settings.shopPhone}',
                            style: const pw.TextStyle(fontSize: 10)),
                      if (settings.shopGstin.isNotEmpty)
                        pw.Text('GSTIN: ${settings.shopGstin}',
                            style: const pw.TextStyle(fontSize: 10)),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'CREDIT INVOICE',
                        style: pw.TextStyle(
                          fontSize: 16,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text('Invoice: ${sale.invoiceNo ?? sale.id}'),
                      pw.Text('Date: $dateStr'),
                    ],
                  ),
                ],
              ),
              pw.Divider(),
              pw.SizedBox(height: 8),
              pw.Text('Billed To:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
              pw.Text(customer.name),
              pw.Text('Phone: ${customer.phone}'),
              if (customer.address != null && customer.address!.isNotEmpty)
                pw.Text(customer.address!),
              pw.SizedBox(height: 16),
              pw.TableHelper.fromTextArray(
                headers: ['#', 'Product', 'Qty', 'Rate', 'Total'],
                data: [
                  for (var i = 0; i < items.length; i++)
                    [
                      '${i + 1}',
                      items[i].productName,
                      '${items[i].qty}',
                      Money.format(items[i].unitPricePaise),
                      Money.format(items[i].lineTotalPaise),
                    ],
                ],
                headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
                cellAlignments: {
                  0: pw.Alignment.center,
                  1: pw.Alignment.centerLeft,
                  2: pw.Alignment.center,
                  3: pw.Alignment.centerRight,
                  4: pw.Alignment.centerRight,
                },
              ),
              pw.SizedBox(height: 16),
              pw.Align(
                alignment: pw.Alignment.centerRight,
                child: pw.Text(
                  'Total: ${Money.format(sale.totalPaise)}',
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.green800,
                  ),
                ),
              ),
              if (sale.note != null && sale.note!.isNotEmpty) ...[
                pw.SizedBox(height: 12),
                pw.Text('Note: ${sale.note}'),
              ],
              pw.Spacer(),
              pw.Divider(),
              pw.Center(
                child: pw.Text(
                  'Thank you for choosing ${settings.shopName}',
                  style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
                ),
              ),
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  static Future<Uint8List> generateReceiptPdf({
    required AppSettings settings,
    required Customer customer,
    required Payment payment,
    required int balanceAfterPaise,
  }) async {
    final doc = pw.Document();
    final dateStr = DateFormat('dd MMM yyyy, hh:mm a').format(payment.paymentDate);

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(28),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                settings.shopName,
                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.green800,
                ),
              ),
              if (settings.shopAddress.isNotEmpty)
                pw.Text(settings.shopAddress,
                    style: const pw.TextStyle(fontSize: 9)),
              if (settings.shopPhone.isNotEmpty)
                pw.Text('Phone: ${settings.shopPhone}',
                    style: const pw.TextStyle(fontSize: 9)),
              pw.Divider(),
              pw.SizedBox(height: 8),
              pw.Text(
                'PAYMENT RECEIPT',
                style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text('Receipt No: ${payment.receiptNo ?? payment.id}'),
              pw.Text('Date: $dateStr'),
              pw.SizedBox(height: 12),
              pw.Text('Received From: ${customer.name}'),
              pw.Text('Phone: ${customer.phone}'),
              pw.SizedBox(height: 12),
              pw.TableHelper.fromTextArray(
                headers: ['Description', 'Amount'],
                data: [
                  [
                    'Payment (${payment.method.toUpperCase()})${payment.note != null && payment.note!.isNotEmpty ? ' - ${payment.note}' : ''}',
                    Money.format(payment.amountPaise),
                  ],
                ],
                headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
              ),
              pw.SizedBox(height: 14),
              pw.Text(
                'Remaining Balance: ${Money.format(balanceAfterPaise)}',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12),
              ),
              pw.Spacer(),
              pw.Divider(),
              pw.Center(
                child: pw.Text(
                  'This is a computer-generated receipt.',
                  style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                ),
              ),
            ],
          );
        },
      ),
    );

    return doc.save();
  }
}