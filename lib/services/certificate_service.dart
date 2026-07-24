import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/letter_category.dart';
import 'progress_store.dart';

const _earnedKey = 'certificate_earned';
const _earnedDateKey = 'certificate_earned_date';

/// Tracks and renders the single "mastered the whole Chakma alphabet"
/// certificate: earned once every letter in every [practiceCategories]
/// category has reached [ProgressStore.masteryTarget].
///
/// The earned flag is permanent in shared_preferences, so the certificate
/// (and the date on it) stays available and unchanged once unlocked, no
/// matter how the user's mastery counts move afterwards.
class CertificateService {
  CertificateService._();

  /// Whether the certificate has already been earned.
  static Future<bool> isEarned() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_earnedKey) ?? false;
  }

  /// The date the certificate was earned, if it has been.
  static Future<DateTime?> earnedDate() async {
    final prefs = await SharedPreferences.getInstance();
    final iso = prefs.getString(_earnedDateKey);
    return iso == null ? null : DateTime.tryParse(iso);
  }

  /// Checks every category for full mastery and, the first time all of
  /// them are, permanently marks the certificate earned. Returns `true`
  /// only on the call that newly earns it, so callers can celebrate once.
  static Future<bool> checkAndMarkEarned() async {
    if (await isEarned()) return false;

    for (final category in practiceCategories) {
      final mastered = await ProgressStore.masteredGlyphs(category.letters);
      if (mastered.length < category.letters.length) return false;
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_earnedKey, true);
    await prefs.setString(_earnedDateKey, DateTime.now().toIso8601String());
    return true;
  }

  /// Renders the certificate PDF for [name]. Only meaningful once
  /// [isEarned] is true; the earned date is baked into the document.
  static Future<Uint8List> generatePdf(String name) async {
    final fontData =
        await rootBundle.load('assets/fonts/NotoSansChakma-Regular.ttf');
    final chakmaFont = pw.Font.ttf(fontData);
    final earned = await earnedDate() ?? DateTime.now();
    final dateText = '${earned.year}-${earned.month.toString().padLeft(2, '0')}'
        '-${earned.day.toString().padLeft(2, '0')}';

    // A handful of glyphs across all three categories, purely decorative.
    final glyphSample = [
      for (final category in practiceCategories) category.letters.first.glyph,
    ].join('   ');

    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        theme: pw.ThemeData.withFont(fontFallback: [chakmaFont]),
        build: (context) => pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.teal700, width: 3),
          ),
          margin: const pw.EdgeInsets.all(12),
          padding: const pw.EdgeInsets.all(36),
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Text(
                'Certificate of Achievement',
                style: pw.TextStyle(
                    fontSize: 30, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 24),
              pw.Text('This certifies that', style: const pw.TextStyle(fontSize: 14)),
              pw.SizedBox(height: 12),
              pw.Text(
                name,
                style: pw.TextStyle(
                    fontSize: 26,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.teal800),
              ),
              pw.SizedBox(height: 12),
              pw.Text(
                'has successfully mastered the Chakma script —\n'
                'all consonants, vowels, and numbers — in Ojha Paath Sigi.',
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(fontSize: 14),
              ),
              pw.SizedBox(height: 24),
              pw.Text(glyphSample, style: pw.TextStyle(fontSize: 28, font: chakmaFont)),
              pw.SizedBox(height: 24),
              pw.Text('Earned on $dateText', style: const pw.TextStyle(fontSize: 12)),
            ],
          ),
        ),
      ),
    );
    return doc.save();
  }
}
