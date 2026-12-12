import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/scheme.dart';
import '../models/scheme_row.dart';

class PdfExportService {
  // Soft green header fill matching web #E6F1EA
  static const PdfColor headerFillColor = PdfColor.fromInt(0xFFE6F1EA);
  static const PdfColor midTermFillColor = PdfColor.fromInt(0xFFFEF3C7);
  static const PdfColor midTermTextColor = PdfColor.fromInt(0xFF92400E);
  static const PdfColor assessmentFillColor = PdfColor.fromInt(0xFFE6F1EA);
  static const PdfColor assessmentTextColor = PdfColor.fromInt(0xFF166534);
  static const PdfColor textDark = PdfColor.fromInt(0xFF141414);
  static const PdfColor textMuted = PdfColor.fromInt(0xFF666666);
  static const PdfColor borderColor = PdfColor.fromInt(0xFFBEBEBE);
  static const PdfColor innerBorderColor = PdfColor.fromInt(0xFFD1D5DB);

  /// Generate printable 10-column landscape PDF bytes matching web jspdf-autotable specification
  static Future<Uint8List> generateSchemePdf(Scheme scheme) async {
    final pdf = pw.Document();

    final fontRegular = await PdfGoogleFonts.openSansRegular();
    final fontBold = await PdfGoogleFonts.openSansBold();
    final fontItalic = await PdfGoogleFonts.openSansItalic();

    final theme = pw.ThemeData.withFont(
      base: fontRegular,
      bold: fontBold,
      italic: fontItalic,
    );

    final sortedRows = List<SchemeRow>.from(scheme.rows)
      ..sort((a, b) => a.position.compareTo(b.position));

    // -------------------------------------------------------------
    // 1. COVER PAGE (Centered vertically, Landscape A4)
    // -------------------------------------------------------------
    pdf.addPage(
      pw.Page(
        theme: theme,
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(36), // 0.5 in
        build: (pw.Context context) {
          final schoolStr = scheme.schoolName?.trim().isNotEmpty == true ? scheme.schoolName! : '____________________________________';
          final teacherStr = scheme.teacherName?.trim().isNotEmpty == true ? scheme.teacherName! : '____________________________________';
          final tscStr = scheme.tscNumber?.trim().isNotEmpty == true ? scheme.tscNumber! : '____________________';
          final hodStr = scheme.hodName?.trim().isNotEmpty == true ? scheme.hodName! : '____________________________________';

          return pw.Center(
            child: pw.Column(
              mainAxisAlignment: pw.MainAxisAlignment.center,
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Text(
                  'SCHEMES OF WORK',
                  style: pw.TextStyle(fontSize: 26, fontWeight: pw.FontWeight.bold, color: textDark),
                ),
                pw.SizedBox(height: 10),
                pw.Text(
                  (scheme.subjectName ?? 'LEARNING AREA').toUpperCase(),
                  style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: textDark),
                ),
                pw.SizedBox(height: 6),
                pw.Text(
                  '${scheme.gradeName ?? "Grade"} — ${scheme.year} — ${scheme.termName}',
                  style: const pw.TextStyle(fontSize: 14, color: PdfColors.grey700),
                ),
                pw.SizedBox(height: 36),

                // Centered Details Box
                pw.Container(
                  width: 380,
                  padding: const pw.EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: borderColor, width: 0.5),
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      _buildCoverField('School:', schoolStr),
                      pw.SizedBox(height: 8),
                      _buildCoverField('Teacher:', teacherStr),
                      pw.SizedBox(height: 8),
                      _buildCoverField('TSC Number:', tscStr),
                      if (scheme.referenceBookTitle != null && scheme.referenceBookTitle!.trim().isNotEmpty) ...[
                        pw.SizedBox(height: 8),
                        _buildCoverField('Reference book:', scheme.referenceBookTitle!),
                      ],
                      pw.SizedBox(height: 14),
                      _buildCoverField('H.O.D:', hodStr),
                      pw.SizedBox(height: 8),
                      _buildCoverField('Signature: ____________________', 'Date: ____________'),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    // -------------------------------------------------------------
    // 2. SCHEME TABLE MULTI-PAGE (Landscape A4, 10 columns, repeating header)
    // -------------------------------------------------------------
    pdf.addPage(
      pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.fromLTRB(20, 22, 20, 22),
        footer: (pw.Context context) {
          return pw.Container(
            margin: const pw.EdgeInsets.only(top: 6),
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              'Page ${context.pageNumber}',
              style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
            ),
          );
        },
        build: (pw.Context context) {
          final tableTitle =
              '${scheme.subjectName ?? "Subject"} — ${scheme.gradeName ?? "Grade"} — ${scheme.termName} ${scheme.year}';
          return [
            pw.Center(
              child: pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 8),
                child: pw.Text(
                  tableTitle,
                  style: pw.TextStyle(fontSize: 11.5, fontWeight: pw.FontWeight.bold, color: textDark),
                ),
              ),
            ),
            pw.Table(
              border: pw.TableBorder.all(color: borderColor, width: 0.5),
              columnWidths: const {
                0: pw.FixedColumnWidth(28),  // Week
                1: pw.FixedColumnWidth(30),  // Lesson
                2: pw.FixedColumnWidth(68),  // Strand
                3: pw.FixedColumnWidth(76),  // Sub-strand
                4: pw.FixedColumnWidth(135), // Specific Learning Outcomes
                5: pw.FixedColumnWidth(84),  // Key Inquiry Question(s)
                6: pw.FixedColumnWidth(130), // Learning Experiences
                7: pw.FixedColumnWidth(80),  // Learning Resources
                8: pw.FixedColumnWidth(82),  // Assessment Methods
                9: pw.FixedColumnWidth(88),  // Reflection
              },
              children: [
                // Repeating Header Row (#E6F1EA Soft Green fill, matches web)
                pw.TableRow(
                  repeat: true,
                  decoration: const pw.BoxDecoration(color: headerFillColor),
                  children: [
                    _buildHeaderCell('Week', align: pw.TextAlign.center),
                    _buildHeaderCell('Lesson', align: pw.TextAlign.center),
                    _buildHeaderCell('Strand'),
                    _buildHeaderCell('Sub-strand'),
                    _buildHeaderCell('Specific Learning Outcomes'),
                    _buildHeaderCell('Key Inquiry Question(s)'),
                    _buildHeaderCell('Learning Experiences'),
                    _buildHeaderCell('Learning Resources'),
                    _buildHeaderCell('Assessment Methods'),
                    _buildHeaderCell('Reflection'),
                  ],
                ),
                // Table Data Rows
                ...sortedRows.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final row = entry.value;
                  final isFirstInWeek = idx == 0 || sortedRows[idx - 1].weekNumber != row.weekNumber;

                  if (row.isMilestone) {
                    final isMid = row.milestoneType == MilestoneType.halfTerm;
                    final mLabel = row.strandName.trim().isNotEmpty
                        ? row.strandName.trim()
                        : (isMid ? 'MID-TERM' : 'ASSESSMENT');
                    final fillColor = isMid ? midTermFillColor : assessmentFillColor;
                    final labelColor = isMid ? midTermTextColor : assessmentTextColor;
                    final reflText = row.reflections.trim().isNotEmpty ? row.reflections.trim() : mLabel;

                    return pw.TableRow(
                      decoration: pw.BoxDecoration(color: fillColor),
                      children: [
                        _buildDataCell(
                          isFirstInWeek ? '${row.weekNumber}' : '',
                          align: pw.TextAlign.center,
                          bold: true,
                          bgColor: PdfColors.white,
                        ),
                        _buildDataCell(
                          '${row.lessonNumber}',
                          align: pw.TextAlign.center,
                          bgColor: PdfColors.white,
                        ),
                        _buildDataCell(''),
                        _buildDataCell(''),
                        _buildDataCell(mLabel, align: pw.TextAlign.center, bold: true, color: labelColor),
                        _buildDataCell(''),
                        _buildDataCell(''),
                        _buildDataCell(''),
                        _buildDataCell(''),
                        _buildDataCell(
                          reflText,
                          align: pw.TextAlign.center,
                          color: textMuted,
                          bgColor: PdfColors.white,
                        ),
                      ],
                    );
                  }

                  final reflDisplay = row.reflections.trim().isNotEmpty
                      ? row.reflections.trim()
                      : '(Handwritten after lesson)';

                  return pw.TableRow(
                    decoration: pw.BoxDecoration(
                      color: (row.position % 2 == 1) ? const PdfColor.fromInt(0xFFFAFAFA) : PdfColors.white,
                    ),
                    children: [
                      _buildDataCell(isFirstInWeek ? '${row.weekNumber}' : '', align: pw.TextAlign.center, bold: true),
                      _buildDataCell('${row.lessonNumber}', align: pw.TextAlign.center),
                      _buildDataCell(row.strandName),
                      _buildDataCell(row.subStrandName),
                      _buildOutcomesCell(row.learningOutcomes),
                      _buildListCell(row.keyInquiryQuestions),
                      _buildListCell(row.learningExperiences),
                      _buildListCell(row.learningResources),
                      _buildListCell(row.assessmentMethods),
                      _buildDataCell(reflDisplay),
                    ],
                  );
                }),
              ],
            ),
          ];
        },
      ),
    );

    return pdf.save();
  }

  static pw.Widget _buildCoverField(String label, String value) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.center,
      children: [
        pw.Text(
          '$label ',
          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: textDark),
        ),
        pw.Text(
          value,
          style: const pw.TextStyle(fontSize: 10, color: textDark),
        ),
      ],
    );
  }

  static pw.Widget _buildHeaderCell(String text, {pw.TextAlign align = pw.TextAlign.left}) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 2.5, vertical: 3.5),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          color: textDark,
          fontSize: 7.5,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
  }

  static pw.Widget _buildDataCell(
    String text, {
    pw.TextAlign align = pw.TextAlign.left,
    bool bold = false,
    PdfColor? color,
    PdfColor? bgColor,
  }) {
    return pw.Container(
      color: bgColor,
      padding: const pw.EdgeInsets.symmetric(horizontal: 2.5, vertical: 2.5),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 7,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: color ?? textDark,
          lineSpacing: 1.05,
        ),
      ),
    );
  }

  static pw.Widget _buildOutcomesCell(List<String> outcomes) {
    if (outcomes.isEmpty) return _buildDataCell('');

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 2.5, vertical: 2.5),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: outcomes.asMap().entries.map((entry) {
          final isLeadIn = entry.key == 0 && entry.value.toLowerCase().startsWith('by the end of the sub strand');
          return pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 1.0),
            child: pw.Text(
              entry.value,
              style: pw.TextStyle(
                fontSize: 7,
                fontStyle: isLeadIn ? pw.FontStyle.italic : pw.FontStyle.normal,
                color: textDark,
                lineSpacing: 1.05,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  static pw.Widget _buildListCell(List<String> items) {
    if (items.isEmpty) return _buildDataCell('');

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 2.5, vertical: 2.5),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: items.map((item) {
          return pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 1.0),
            child: pw.Text(
              item,
              style: const pw.TextStyle(fontSize: 7, color: textDark, lineSpacing: 1.05),
            ),
          );
        }).toList(),
      ),
    );
  }

  /// Print or open Native PDF Preview (AirPrint / Mopria)
  static Future<void> printScheme(Scheme scheme) async {
    final pdfBytes = await generateSchemePdf(scheme);
    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdfBytes,
      name: '${scheme.subjectName ?? "Scheme"}_${scheme.termName}_${scheme.year}.pdf',
    );
  }

  /// Native Share PDF file (WhatsApp, Gmail, Telegram)
  static Future<void> shareSchemePdf(Scheme scheme) async {
    final pdfBytes = await generateSchemePdf(scheme);
    await Printing.sharePdf(
      bytes: pdfBytes,
      filename: '${scheme.subjectName ?? "Scheme"}_${scheme.termName}_${scheme.year}.pdf',
    );
  }
}
