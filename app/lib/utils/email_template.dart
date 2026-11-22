/// Builds a full inline-CSS HTML email that matches the Osmi Lab design.
/// Dark charcoal header with gold accents, white card body, formula table.
String buildEmailHtml({
  required String participantName,
  required String perfumeName,
  required String date,
  required Map<String, double> formulaGrams,
  double? totalEffectiveGrams,
  double Function(String)? effectiveGramsOf,
  String Function(String)? dilutionLabelOf,
}) {
  // Fall back to raw grams when dilution-aware values are not supplied
  final double totalGrams = totalEffectiveGrams ??
      formulaGrams.values.fold(0.0, (a, b) => a + b);
  double pctOf(String material) {
    if (totalGrams == 0) return 0.0;
    final g = effectiveGramsOf != null
        ? effectiveGramsOf(material)
        : (formulaGrams[material] ?? 0.0);
    return g / totalGrams * 100;
  }
  String dilOf(String material) => dilutionLabelOf != null ? dilutionLabelOf(material) : '';

  // Sort entries by percentage descending
  final sorted = formulaGrams.entries.toList()
    ..sort((a, b) => pctOf(b.key).compareTo(pctOf(a.key)));

  final displayName = perfumeName.isEmpty ? 'My Perfume' : perfumeName;

  // Build formula rows HTML
  final rowsBuffer = StringBuffer();
  for (final entry in sorted) {
    final pct   = pctOf(entry.key).toStringAsFixed(1);
    final grams = entry.value.toStringAsFixed(2);
    final dil   = dilOf(entry.key);
    rowsBuffer.write('''
      <tr>
        <td style="
          padding: 10px 16px;
          font-family: Georgia, 'Times New Roman', serif;
          font-size: 14px;
          color: #2C2C2C;
          border-bottom: 1px solid #F0EBE1;
        ">
          ${_escapeHtml(entry.key)}
          ${dil.isNotEmpty ? '''<span style="
            display: inline-block;
            margin-left: 7px;
            font-family: \'Helvetica Neue\', Helvetica, Arial, sans-serif;
            font-size: 10px;
            font-weight: 700;
            color: #8A7E72;
            background: #F0EBE1;
            border-radius: 4px;
            padding: 1px 5px;
            letter-spacing: 0.3px;
            vertical-align: middle;
          ">$dil</span>''' : ''}
        </td>
        <td style="
          padding: 10px 16px;
          font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
          font-size: 13px;
          color: #8A7E72;
          text-align: right;
          border-bottom: 1px solid #F0EBE1;
        ">
          ${grams}g
        </td>
        <td style="
          padding: 10px 16px;
          font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
          font-size: 14px;
          font-weight: 700;
          color: #C9963A;
          text-align: right;
          border-bottom: 1px solid #F0EBE1;
        ">
          $pct%
        </td>
      </tr>
''');
  }

  return '''<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Your Osmi Lab Formula — $displayName</title>
</head>
<body style="
  margin: 0;
  padding: 0;
  background-color: #F5F0E8;
  font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
  -webkit-font-smoothing: antialiased;
">
  <!-- Outer wrapper -->
  <table width="100%" cellpadding="0" cellspacing="0" border="0"
         style="background-color: #F5F0E8; padding: 40px 0;">
    <tr>
      <td align="center">

        <!-- Card container -->
        <table width="600" cellpadding="0" cellspacing="0" border="0"
               style="
                 max-width: 600px;
                 width: 100%;
                 background-color: #FFFFFF;
                 border-radius: 16px;
                 overflow: hidden;
                 box-shadow: 0 4px 24px rgba(0,0,0,0.10);
               ">

          <!-- ── DARK HEADER ── -->
          <tr>
            <td style="
              background-color: #1E1C18;
              padding: 40px 48px 36px;
              text-align: center;
            ">
              <!-- Gold star ornament -->
              <div style="
                font-size: 22px;
                color: #C9963A;
                letter-spacing: 12px;
                margin-bottom: 12px;
              ">✦ ✦ ✦</div>

              <!-- Brand name -->
              <div style="
                font-family: Georgia, 'Times New Roman', serif;
                font-size: 13px;
                color: #C9963A;
                letter-spacing: 5px;
                text-transform: uppercase;
                margin-bottom: 6px;
              ">Osmi Lab</div>

              <!-- Tagline -->
              <div style="
                font-family: Georgia, 'Times New Roman', serif;
                font-size: 11px;
                color: #8A7E72;
                letter-spacing: 3px;
                text-transform: uppercase;
              ">Essence &amp; Workshops</div>

              <!-- Gold divider -->
              <div style="
                width: 60px;
                height: 1px;
                background-color: #C9963A;
                margin: 20px auto 0;
                opacity: 0.6;
              "></div>
            </td>
          </tr>

          <!-- ── PERFUME NAME SECTION ── -->
          <tr>
            <td style="
              background-color: #1E1C18;
              padding: 0 48px 44px;
              text-align: center;
            ">
              <!-- Perfume name -->
              <div style="
                font-family: Georgia, 'Times New Roman', serif;
                font-size: 36px;
                font-weight: normal;
                color: #C9963A;
                letter-spacing: 1px;
                line-height: 1.2;
                margin-bottom: 10px;
              ">$displayName</div>

              <!-- By participant -->
              <div style="
                font-family: Georgia, 'Times New Roman', serif;
                font-size: 15px;
                color: #A89880;
                font-style: italic;
                margin-bottom: 4px;
              ">by $participantName</div>

              <!-- Date -->
              <div style="
                font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                font-size: 11px;
                color: #6B6055;
                letter-spacing: 1px;
              ">$date</div>
            </td>
          </tr>

          <!-- ── WHITE BODY ── -->
          <!-- Greeting -->
          <tr>
            <td style="padding: 40px 48px 0;">
              <p style="
                font-family: Georgia, 'Times New Roman', serif;
                font-size: 16px;
                color: #2C2C2C;
                line-height: 1.7;
                margin: 0 0 16px;
              ">Dear $participantName,</p>
              <p style="
                font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                font-size: 14px;
                color: #6B6055;
                line-height: 1.8;
                margin: 0;
              ">
                Thank you for joining us at Osmi Lab. It was a pleasure sharing the
                world of scent with you. Below you'll find the formula you created —
                your very own signature scent.
              </p>
            </td>
          </tr>

          <!-- ── FORMULA CARD ── -->
          <tr>
            <td style="padding: 32px 48px 0;">

              <!-- Card -->
              <table width="100%" cellpadding="0" cellspacing="0" border="0"
                     style="
                       background-color: #FAFAF8;
                       border-radius: 12px;
                       border: 1px solid #EDE8DC;
                       overflow: hidden;
                     ">

                <!-- Card header -->
                <tr>
                  <td colspan="3" style="
                    padding: 16px 16px 12px;
                    border-bottom: 2px solid #EDE8DC;
                  ">
                    <span style="
                      font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                      font-size: 10px;
                      font-weight: 700;
                      color: #8A7E72;
                      letter-spacing: 2px;
                      text-transform: uppercase;
                    ">Your Formula</span>
                  </td>
                </tr>

                <!-- Column headers -->
                <tr style="background-color: #F5F0E8;">
                  <td style="
                    padding: 8px 16px;
                    font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                    font-size: 9px;
                    font-weight: 700;
                    color: #8A7E72;
                    letter-spacing: 2px;
                    text-transform: uppercase;
                  ">Material</td>
                  <td style="
                    padding: 8px 16px;
                    font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                    font-size: 9px;
                    font-weight: 700;
                    color: #8A7E72;
                    letter-spacing: 2px;
                    text-transform: uppercase;
                    text-align: right;
                  ">Grams</td>
                  <td style="
                    padding: 8px 16px;
                    font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                    font-size: 9px;
                    font-weight: 700;
                    color: #8A7E72;
                    letter-spacing: 2px;
                    text-transform: uppercase;
                    text-align: right;
                  ">%</td>
                </tr>

                <!-- Formula rows -->
                $rowsBuffer

                <!-- Total row -->
                <tr style="background-color: #F5F0E8;">
                  <td style="
                    padding: 12px 16px;
                    font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                    font-size: 13px;
                    font-weight: 700;
                    color: #2C2C2C;
                  ">Total</td>
                  <td style="
                    padding: 12px 16px;
                    font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                    font-size: 13px;
                    font-weight: 700;
                    color: #2C2C2C;
                    text-align: right;
                  ">
                    ${formulaGrams.values.fold(0.0, (a, b) => a + b).toStringAsFixed(2)}g
                  </td>
                  <td style="
                    padding: 12px 16px;
                    font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                    font-size: 14px;
                    font-weight: 700;
                    color: #C9963A;
                    text-align: right;
                  ">100%</td>
                </tr>

              </table>
            </td>
          </tr>

          <!-- ── REORDER SECTION ── -->
          <tr>
            <td style="padding: 32px 48px 0;">
              <table width="100%" cellpadding="0" cellspacing="0" border="0"
                     style="
                       background-color: #FBF8F2;
                       border-radius: 12px;
                       border: 1px solid #EDE8DC;
                       padding: 24px;
                     ">
                <tr>
                  <td style="padding: 24px;">
                    <div style="
                      font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                      font-size: 10px;
                      font-weight: 700;
                      color: #C9963A;
                      letter-spacing: 2px;
                      text-transform: uppercase;
                      margin-bottom: 10px;
                    ">Want more of your perfume?</div>
                    <p style="
                      font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                      font-size: 13px;
                      color: #6B6055;
                      line-height: 1.7;
                      margin: 0;
                    ">
                      If you'd like to order more of <strong style="color: #2C2C2C;">$displayName</strong>,
                      simply reply to this email and we'll be happy to discuss
                      quantities and pricing for you.
                    </p>
                  </td>
                </tr>
              </table>
            </td>
          </tr>

          <!-- ── FOOTER ── -->
          <tr>
            <td style="
              padding: 40px 48px 48px;
              text-align: center;
            ">
              <!-- Divider -->
              <div style="
                width: 60px;
                height: 1px;
                background-color: #C9963A;
                margin: 0 auto 24px;
                opacity: 0.4;
              "></div>

              <div style="
                font-family: Georgia, 'Times New Roman', serif;
                font-size: 13px;
                color: #8A7E72;
                letter-spacing: 3px;
                text-transform: uppercase;
                margin-bottom: 6px;
              ">Osmi Lab</div>

              <div style="
                font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                font-size: 12px;
                color: #A89880;
                margin-bottom: 4px;
              ">osmilabworkshop@gmail.com</div>

              <div style="
                font-size: 18px;
                color: #C9963A;
                letter-spacing: 8px;
                margin-top: 16px;
                opacity: 0.5;
              ">✦</div>
            </td>
          </tr>

        </table>
        <!-- /Card container -->

      </td>
    </tr>
  </table>
</body>
</html>''';
}

String _escapeHtml(String text) {
  return text
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');
}
