import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/session_data.dart';
import '../../theme/app_theme.dart';
import '../../utils/session_manager.dart';
import '../../utils/stored_color.dart';
import '../../widgets/master_save_banner.dart';

class MasterParticipantScreen extends StatefulWidget {
  final String sessionId;
  final String participantName;
  final String chosenBase;
  final Map<String, double> initialFormula;
  final bool masterFinished;
  // Participant data for the read-only view when base is not yet chosen
  final Map<String, dynamic> materialRatings;
  final Map<String, dynamic> accordAnswers;
  final Map<String, dynamic> colorAssociations;

  const MasterParticipantScreen({
    super.key,
    required this.sessionId,
    required this.participantName,
    required this.chosenBase,
    required this.initialFormula,
    this.masterFinished = false,
    this.materialRatings  = const {},
    this.accordAnswers    = const {},
    this.colorAssociations = const {},
  });

  @override
  State<MasterParticipantScreen> createState() =>
      _MasterParticipantScreenState();
}

class _MasterParticipantScreenState extends State<MasterParticipantScreen> {
  static const _bg      = Color(0xFF2C2C2C);
  static const _gold    = Color(0xFFC9963A);
  static const _linen   = Color(0xFFF5F0E8);
  static const _muted   = Color(0xFF8A8070);
  static const _cardBg  = Color(0xFF3A3530);

  late Map<String, double> _formula;
  late bool _finished;

  Map<String, double> get _baseMap => k4160Base;

  String get _baseLabel {
    if (widget.chosenBase == '4160tuesdays') return '4160 Tuesdays';
    return 'No base chosen yet';
  }

  double get _totalGrams {
    if (widget.chosenBase.isEmpty) return 0.0;
    return _formula.values.fold(0.0, (sum, v) => sum + v);
  }

  Map<String, double> get _addedEntries => {
    for (final e in _formula.entries)
      if (!_baseMap.containsKey(e.key)) e.key: e.value,
  };

  @override
  void initState() {
    super.initState();
    _finished = widget.masterFinished;
    _formula  = Map.from(widget.initialFormula);
    // Only seed from base map if the base has been chosen.
    if (widget.chosenBase.isNotEmpty) {
      for (final e in _baseMap.entries) {
        _formula.putIfAbsent(e.key, () => e.value);
      }
    }
  }

  Future<void> _pushUpdate() async {
    await SessionManager.updateParticipantFormula(
      sessionId: widget.sessionId,
      formulaGrams: _formula,
    );
  }

  void _removeMaterial(String material) {
    if (_baseMap.containsKey(material)) return;
    setState(() => _formula.remove(material));
    _pushUpdate();
  }

  void _showAddMaterialSheet(String material) {
    final existing = _formula[material] ?? 0.0;
    // Pre-fill 10% of total for these materials when first added
    const _tenPctMaterials = {'Methyl Anthranilate', 'Ambroxan'};
    final prefillVal = (_tenPctMaterials.contains(material) && existing == 0.0)
        ? (_totalGrams > 0 ? _totalGrams * 0.10 : 0.70)
        : null;
    final ctrl = TextEditingController(
      text: prefillVal != null ? prefillVal.toStringAsFixed(2) : '',
    );
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(32, 28, 32, 36),
          decoration: const BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(material,
                  style: GoogleFonts.cormorantGaramond(
                      fontSize: 24, color: _gold, fontWeight: FontWeight.w500)),
              if (existing > 0) ...[
                const SizedBox(height: 8),
                Text(
                  'Currently: ${existing.toStringAsFixed(2)}g',
                  style: GoogleFonts.jost(fontSize: 12, color: _muted),
                ),
              ],
              const SizedBox(height: 20),
              TextField(
                controller: ctrl,
                autofocus: true,
                // signed: true shows a minus key on the keyboard
                keyboardType: const TextInputType.numberWithOptions(
                    decimal: true, signed: true),
                inputFormatters: [
                  // Allow an optional leading minus, then digits / decimal
                  FilteringTextInputFormatter.allow(RegExp(r'^-?\d*\.?\d*')),
                ],
                style: GoogleFonts.jost(
                    fontSize: 24, color: _linen, fontWeight: FontWeight.w400),
                cursorColor: _gold,
                decoration: InputDecoration(
                  hintText: 'Enter grams to add (use - to subtract)',
                  hintStyle: GoogleFonts.jost(fontSize: 14, color: _muted),
                  suffixText: 'g',
                  suffixStyle: GoogleFonts.jost(fontSize: 18, color: _gold),
                  enabledBorder: UnderlineInputBorder(
                    borderSide:
                        BorderSide(color: _gold.withValues(alpha: 0.4)),
                  ),
                  focusedBorder: const UnderlineInputBorder(
                    borderSide: BorderSide(color: _gold, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _gold,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () {
                    final val = double.tryParse(ctrl.text.trim());
                    if (val != null && val != 0) {
                      final newVal =
                          ((existing) + val).clamp(0.0, double.infinity);
                      setState(() {
                        if (newVal <= 0) {
                          _formula.remove(material);
                        } else {
                          _formula[material] = newVal;
                        }
                      });
                      _pushUpdate();
                    }
                    Navigator.of(context).pop();
                  },
                  child: Text('Apply',
                      style: GoogleFonts.jost(
                          fontSize: 16, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _finish() async {
    if (_finished) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: _cardBg,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Finish formula?',
            style: GoogleFonts.cormorantGaramond(
                fontSize: 22, color: _gold, fontWeight: FontWeight.w500)),
        content: Text(
          "${widget.participantName}'s tablet will automatically navigate to the summary screen.",
          style:
              GoogleFonts.jost(fontSize: 14, color: _linen.withValues(alpha: 0.8)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('Cancel',
                style: GoogleFonts.jost(fontSize: 14, color: _muted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('Finish',
                style: GoogleFonts.jost(
                    fontSize: 14, color: _gold, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await SessionManager.finishParticipantFormula(
          sessionId: widget.sessionId);
      setState(() => _finished = true);
      if (mounted) Navigator.of(context).pop();
    }
  }

  Future<void> _removeParticipant() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: _cardBg,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Remove ${widget.participantName}?',
            style: GoogleFonts.cormorantGaramond(
                fontSize: 20, color: _gold, fontWeight: FontWeight.w500)),
        content: Text(
          'Remove ${widget.participantName} from this session? Their data will remain saved.',
          style:
              GoogleFonts.jost(fontSize: 14, color: _linen.withValues(alpha: 0.8)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('Cancel',
                style: GoogleFonts.jost(fontSize: 14, color: _muted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('Remove',
                style: GoogleFonts.jost(
                    fontSize: 14,
                    color: Colors.redAccent,
                    fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await SessionManager.removeParticipant(sessionId: widget.sessionId);
      if (mounted) Navigator.of(context).pop();
    }
  }

  // ── Build ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final hasBase = widget.chosenBase.isNotEmpty;

    return Scaffold(
      backgroundColor: _bg,
      body: Column(
        children: [
          const MasterSaveBanner(),
          // ── Top bar ────────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
            decoration: BoxDecoration(
              border: Border(
                bottom:
                    BorderSide(color: _gold.withValues(alpha: 0.2), width: 1),
              ),
            ),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Icon(Icons.arrow_back_ios_new,
                      color: _gold.withValues(alpha: 0.7), size: 18),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.participantName,
                          style: GoogleFonts.cormorantGaramond(
                              fontSize: 26,
                              color: _gold,
                              fontWeight: FontWeight.w500)),
                      Text(
                        _baseLabel,
                        style: GoogleFonts.jost(
                          fontSize: 12,
                          color: hasBase ? _muted : _muted.withValues(alpha: 0.6),
                          fontStyle: hasBase ? FontStyle.normal : FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                ),
                if (hasBase)
                  Text(
                    'Total: ${_totalGrams.toStringAsFixed(2)}g',
                    style: GoogleFonts.jost(
                        fontSize: 16,
                        color: _gold,
                        fontWeight: FontWeight.w700),
                  ),
                const SizedBox(width: 16),
                Tooltip(
                  message: 'Remove participant',
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: GestureDetector(
                      onTap: _removeParticipant,
                      child: Center(
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.2),
                              width: 1,
                            ),
                          ),
                          child: const Icon(
                            Icons.close,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Content: waiting view OR formula builder ────────────────────
          if (!hasBase)
            Expanded(child: _buildNoBaseView())
          else ...[
            Expanded(child: _buildFormulaContent()),
            _buildFinishButton(),
          ],
        ],
      ),
    );
  }

  // ── No-base read-only view ───────────────────────────────────────────────────

  Widget _buildNoBaseView() {
    final ratings = widget.materialRatings;
    final accords = widget.accordAnswers;
    final colors  = widget.colorAssociations;
    final hasData = ratings.isNotEmpty || accords.isNotEmpty || colors.isNotEmpty;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Left: waiting message
        Expanded(
          flex: 5,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.hourglass_empty_rounded,
                    size: 36, color: _gold.withValues(alpha: 0.35)),
                const SizedBox(height: 16),
                Text(
                  'Waiting for ${widget.participantName}\nto choose their base',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.jost(
                    fontSize: 15,
                    color: _linen.withValues(alpha: 0.5),
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ),

        // Right: read-only participant data
        if (hasData)
          Expanded(
            flex: 4,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 20, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (ratings.isNotEmpty) ...[
                    _sectionLabel('Rated Materials'),
                    const SizedBox(height: 10),
                    _buildRatingsCard(ratings),
                    const SizedBox(height: 20),
                  ],
                  if (accords.isNotEmpty) ...[
                    _sectionLabel('Accord Answers'),
                    const SizedBox(height: 10),
                    _buildAccordsCard(accords),
                    const SizedBox(height: 20),
                  ],
                  if (colors.isNotEmpty) ...[
                    _sectionLabel('Color Associations'),
                    const SizedBox(height: 10),
                    _buildColorsCard(colors),
                  ],
                ],
              ),
            ),
          )
        else
          const Expanded(flex: 4, child: SizedBox.shrink()),
      ],
    );
  }

  Widget _buildRatingsCard(Map<String, dynamic> ratings) {
    final sorted = ratings.entries
        .where((e) => (e.value as num? ?? 0).toInt() > 0)
        .toList()
      ..sort((a, b) => (b.value as num).compareTo(a.value as num));

    if (sorted.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: sorted.map((e) {
          final r = (e.value as num).toInt();
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: _gold.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
              border:
                  Border.all(color: _gold.withValues(alpha: 0.3), width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(e.key,
                    style:
                        GoogleFonts.jost(fontSize: 12, color: _linen)),
                const SizedBox(width: 5),
                ...List.generate(
                    r,
                    (_) => const Icon(Icons.star_rounded,
                        size: 10, color: _gold)),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildAccordsCard(Map<String, dynamic> accords) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: accords.entries.map((e) {
          final accord = kAccords.firstWhere(
            (a) => a.name == e.key,
            orElse: () => kAccords.first,
          );
          final option = accord.options.firstWhere(
            (o) => o.imageName == e.value,
            orElse: () => accord.options.first,
          );
          final correct = e.value == accord.correctImageName;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Icon(
                  correct ? Icons.check_rounded : Icons.close_rounded,
                  size: 14,
                  color: correct
                      ? AppColors.correctAnswer
                      : AppColors.wrongAnswer,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    option.label,
                    style: GoogleFonts.jost(fontSize: 12, color: _linen),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildColorsCard(Map<String, dynamic> colors) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        // Fixed order (kColorMaterials), then any older extras; an empty slot
        // keeps the order stable.
        children: orderedColorSlots(colors).map((slot) {
          final c = slot.color;
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 22,
                height: 14,
                decoration: BoxDecoration(
                  color: c,
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(
                      color: Colors.white
                          .withValues(alpha: c == null ? 0.3 : 0.15),
                      width: 0.5),
                ),
              ),
              const SizedBox(width: 5),
              Text(slot.material,
                  style: GoogleFonts.jost(
                      fontSize: 12,
                      color: c == null ? _linen.withValues(alpha: 0.4) : _linen)),
            ],
          );
        }).toList(),
      ),
    );
  }

  // ── Formula builder content ──────────────────────────────────────────────────

  Widget _buildFormulaContent() {
    final sortedMaterials = [...kAllMaterials]
      ..sort((a, b) => a.name.compareTo(b.name));

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 5,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 20, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionLabel('Base'),
                const SizedBox(height: 10),
                _formulaCard(
                  {for (final k in _baseMap.keys) k: _formula[k] ?? _baseMap[k]!},
                  editable: false,
                ),
                if (_addedEntries.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  _sectionLabel('Added Materials'),
                  const SizedBox(height: 10),
                  _formulaCard(_addedEntries, editable: true),
                ],
              ],
            ),
          ),
        ),
        Expanded(
          flex: 4,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 24, 10),
                child: _sectionLabel('Add Material'),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 24, 24),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: sortedMaterials.map((m) {
                      final alreadyAdded = _formula.containsKey(m.name);
                      return SizedBox(
                        height: 48,
                        child: GestureDetector(
                          onTap: () => _showAddMaterialSheet(m.name),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: alreadyAdded
                                  ? _gold.withValues(alpha: 0.15)
                                  : _cardBg,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: alreadyAdded
                                    ? _gold.withValues(alpha: 0.5)
                                    : _muted.withValues(alpha: 0.3),
                                width: 1,
                              ),
                            ),
                            child: Text(
                              m.name,
                              style: GoogleFonts.jost(
                                fontSize: 12,
                                color: alreadyAdded ? _gold : _linen,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFinishButton() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: _finished ? _muted.withValues(alpha: 0.4) : _gold,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(vertical: 18),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onPressed: _finished ? null : _finish,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_finished) ...[
                const Icon(Icons.check_circle_outline,
                    size: 18, color: Colors.white70),
                const SizedBox(width: 8),
              ],
              Text(
                _finished
                    ? 'Formula already sent'
                    : "Finish ${widget.participantName}'s Formula",
                style: GoogleFonts.jost(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: _finished ? Colors.white54 : Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Helpers ──────────────────────────────────────────────────────────────────

  Widget _sectionLabel(String text) => Text(
        text.toUpperCase(),
        style: GoogleFonts.jost(
          fontSize: 10,
          color: _gold,
          fontWeight: FontWeight.w600,
          letterSpacing: 2,
        ),
      );

  Widget _formulaCard(Map<String, double> grams, {required bool editable}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: grams.entries.map((e) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(
                  child: Text(e.key,
                      style: GoogleFonts.jost(fontSize: 13, color: _linen)),
                ),
                Text(
                  '${e.value.toStringAsFixed(2)}g',
                  style: GoogleFonts.jost(
                      fontSize: 13, color: _gold, fontWeight: FontWeight.w600),
                ),
                if (editable) ...[
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: () => _showAddMaterialSheet(e.key),
                    child: Icon(Icons.add, size: 14, color: _muted),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => _removeMaterial(e.key),
                    child: Icon(Icons.close, size: 14, color: _muted),
                  ),
                ],
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}
