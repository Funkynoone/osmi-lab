import 'dart:convert';
import 'package:flutter/material.dart';

class SessionData {
  String participantName;
  String sessionId; // Firebase document ID — empty if offline
  Map<String, List<String>> materialCategories;
  Map<String, int> materialRatings;
  Map<String, bool> materialStars;
  Map<String, String> accordAnswers;
  Map<String, int> colorAssociations; // stored as ARGB int
  String chosenBase;
  Map<String, double> formulaGrams;
  String perfumeName;
  DateTime sessionDate;
  Map<String, double> formulaPercentages; // normalised to 100%

  SessionData({
    this.participantName = '',
    this.sessionId = '',
    Map<String, List<String>>? materialCategories,
    Map<String, int>? materialRatings,
    Map<String, bool>? materialStars,
    Map<String, String>? accordAnswers,
    Map<String, int>? colorAssociations,
    this.chosenBase = '',
    Map<String, double>? formulaGrams,
    Map<String, double>? formulaPercentages,
    this.perfumeName = '',
    DateTime? sessionDate,
  })  : materialCategories = materialCategories ?? {},
        materialRatings = materialRatings ?? {},
        materialStars = materialStars ?? {},
        accordAnswers = accordAnswers ?? {},
        colorAssociations = colorAssociations ?? {},
        formulaGrams = formulaGrams ?? {},
        formulaPercentages = formulaPercentages ?? {},
        sessionDate = sessionDate ?? DateTime.now();

  Color? getColor(String material) {
    final val = colorAssociations[material];
    if (val == null) return null;
    return Color(val);
  }

  void setColor(String material, Color color) {
    colorAssociations[material] = color.toARGB32();
  }

  Map<String, dynamic> toJson() {
    return {
      'participantName': participantName,
      'materialCategories': materialCategories,
      'materialRatings': materialRatings,
      'materialStars': materialStars,
      'accordAnswers': accordAnswers,
      'colorAssociations':
          colorAssociations.map((k, v) => MapEntry(k, v.toString())),
      'chosenBase': chosenBase,
      'formulaGrams': formulaGrams.map((k, v) => MapEntry(k, v)),
      'formulaPercentages': formulaPercentages.map((k, v) => MapEntry(k, v)),
      'perfumeName': perfumeName,
      'sessionDate': sessionDate.toIso8601String(),
    };
  }

  String toJsonString() => jsonEncode(toJson());
}

// ─── Materials data ───────────────────────────────────────────────────────────

class MaterialData {
  final String name;
  final String imageName;

  const MaterialData({required this.name, required this.imageName});
}

// First 4 = kColorMaterials (color picking happens in their bottom sheet).
const List<MaterialData> kAllMaterials = [
  MaterialData(name: 'Bergamot EO', imageName: 'bergamot'),
  MaterialData(name: 'Ambroxan', imageName: 'ambroxsuper'),
  MaterialData(name: 'Methyl Anthranilate', imageName: 'methylanthranilate'),
  MaterialData(name: 'Gamma Octalactone', imageName: 'gammaoctalactone'),
  MaterialData(name: 'Green Mandarin', imageName: 'greenmandarin'),
  MaterialData(name: 'Heliotropex', imageName: 'heliotropex'),
  MaterialData(name: 'Ethyl Maltol', imageName: 'ethylmaltol'),
  MaterialData(name: 'Veramoss', imageName: 'veramoss'),
  MaterialData(name: 'Safraleine', imageName: 'safraleine'),
  MaterialData(name: 'Phenyl Ethyl Alcohol', imageName: 'phenylethylalcohol'),
  MaterialData(name: 'Cedramber', imageName: 'cedramber'),
  MaterialData(name: 'Iso E Super', imageName: 'isoesuper'),
  MaterialData(name: 'Habanolide', imageName: 'habanolide'),
  MaterialData(name: 'Bacdanol', imageName: 'bacdanol'),
  MaterialData(name: 'Coumarin', imageName: 'coumarin'),
  MaterialData(name: 'Vanillin', imageName: 'vanillin'),
  MaterialData(name: 'Castoreum', imageName: 'castoreum'),
  MaterialData(name: 'Cassis Base 435B', imageName: 'cassisbase'),
  MaterialData(name: 'Cedarwood Texas EO', imageName: 'cedarwoodtexas'),
  MaterialData(name: 'Patchouli EO', imageName: 'patchouli'),
];

/// Categories that older sessions saved under a name that no longer exists.
/// 'Lactonic' was renamed 'Creamy'; 'Green' was removed (returns null).
String? currentCategory(String saved) {
  if (saved == 'Lactonic') return 'Creamy';
  if (saved == 'Green') return null;
  return saved;
}

List<String> currentCategories(Iterable<String> saved) {
  final out = <String>[];
  for (final c in saved) {
    final now = currentCategory(c);
    if (now != null && !out.contains(now)) out.add(now);
  }
  return out;
}

const List<String> kCategories = [
  'Citrus',
  'Floral',
  'Fruity',
  'Aquatic',
  'Woody',
  'Spicy',
  'Musky',
  'Smoky',
  'Creamy',
  'Leather',
  'Earthy',
];

const Map<String, List<String>> kCorrectAnswers = {
  'Bergamot EO': ['Citrus', 'Floral'],
  'Methyl Anthranilate': ['Floral', 'Fruity'],
  'Green Mandarin': ['Citrus', 'Fruity'],
  'Heliotropex': ['Floral', 'Creamy'],
  'Ethyl Maltol': ['Creamy', 'Spicy'],
  'Veramoss': ['Earthy'],
  'Safraleine': ['Spicy', 'Smoky', 'Leather'],
  'Phenyl Ethyl Alcohol': ['Floral'],
  'Cedramber': ['Woody', 'Musky'],
  'Iso E Super': ['Woody', 'Creamy', 'Musky'],
  'Habanolide': ['Musky'],
  'Bacdanol': ['Woody', 'Creamy'],
  'Coumarin': ['Creamy'],
  'Vanillin': ['Creamy'],
  'Castoreum': ['Smoky', 'Leather', 'Musky'],
  'Cassis Base 435B': ['Fruity'],
  'Gamma Octalactone': ['Fruity', 'Creamy'],
  'Cedarwood Texas EO': ['Woody', 'Smoky', 'Spicy'],
  'Ambroxan': ['Aquatic', 'Musky'],
  'Patchouli EO': ['Woody', 'Spicy', 'Earthy'],
};

// ─── Dilution factors ─────────────────────────────────────────────────────────
// How much pure material is in 1g of the solution we add.
// 10% = 0.10, 5% = 0.05, 1% = 0.01
const Map<String, double> kMaterialDilutions = {
  'Bergamot EO':           0.10,
  'Methyl Anthranilate':   0.10,
  'Safraleine':            0.01,
  'Phenyl Ethyl Alcohol':  0.10,
  'Cedramber':             0.10,
  'Iso E Super':           0.10,
  'Habanolide':            0.10,
  'Bacdanol':              0.10,
  'Coumarin':              0.10,
  // Retired from the kit but kept: older sessions contain these and must keep
  // their original percentages (the default would be 10%).
  'Labdanum Abs':          0.05,
  'Vanillin':              0.10,
  'Castoreum':             0.01,
  'Cassis Base 435B':      0.01,
  'Gamma Octalactone':     0.10,
  'Stemone':               0.01,
  'Cedarwood Texas EO':    0.10,
  'Ambroxan':              0.10,
  'Patchouli EO':          0.10,
};

double dilutionOf(String material) {
  final fixed = kMaterialDilutions[material];
  if (fixed != null) return fixed;
  // Custom material with % in the name, e.g. "Rose Abs 5%" → 0.05
  final m = RegExp(r'(\d+(?:[.,]\d+)?)\s*%').firstMatch(material);
  if (m != null) {
    final pct = double.tryParse(m.group(1)!.replaceAll(',', '.'));
    if (pct != null && pct > 0 && pct <= 100) return pct / 100;
  }
  return 0.10;
}

String dilutionLabel(String material) {
  final d = dilutionOf(material);
  final pct = d * 100;
  return pct % 1 == 0 ? '${pct.toStringAsFixed(0)}%' : '${pct.toStringAsFixed(1)}%';
}

// ─── Accords data ─────────────────────────────────────────────────────────────

class AccordOption {
  final String imageName;
  final String label;

  const AccordOption({required this.imageName, required this.label});
}

class AccordData {
  final String name;
  final String correctImageName;
  final List<AccordOption> options;

  const AccordData({
    required this.name,
    required this.correctImageName,
    required this.options,
  });
}

const List<AccordData> kAccords = [
  AccordData(
    name: 'Wild Strawberry',
    correctImageName: 'strawberry',
    options: [
      AccordOption(imageName: 'strawberry', label: 'Wild Strawberry'),
      AccordOption(imageName: 'banana', label: 'Banana'),
      AccordOption(imageName: 'apricot', label: 'Apricot'),
    ],
  ),
  AccordData(
    name: 'Pineapple',
    correctImageName: 'pineapple',
    options: [
      AccordOption(imageName: 'pear', label: 'Pear'),
      AccordOption(imageName: 'mango', label: 'Mango'),
      AccordOption(imageName: 'pineapple', label: 'Pineapple'), // 3rd
    ],
  ),
  AccordData(
    name: 'Melon',
    correctImageName: 'melon',
    options: [
      AccordOption(imageName: 'blueberry', label: 'Blueberry'),
      AccordOption(imageName: 'fig', label: 'Fig'),
      AccordOption(imageName: 'melon', label: 'Melon'), // 3rd
    ],
  ),
  AccordData(
    name: 'Coca Cola',
    correctImageName: 'cocacola',
    options: [
      AccordOption(imageName: 'fanta', label: 'Fanta'),
      AccordOption(imageName: 'cocacola', label: 'Coca Cola'), // 2nd
      AccordOption(imageName: 'sprite', label: 'Sprite'),
    ],
  ),
];

// ─── Base formula data ────────────────────────────────────────────────────────

const Map<String, double> k4160Base = {
  'Bergamot EO': 2.1,
  'Cedramber': 2.1,
  'Iso E Super': 2.1,
  'Vanillin': 0.25,
};

// ─── Color association materials ──────────────────────────────────────────────

const List<String> kColorMaterials = [
  'Bergamot EO',
  'Ambroxan',
  'Methyl Anthranilate',
  'Gamma Octalactone',
];
