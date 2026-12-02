/// A barangay's name as headers show it: without the "(Pob.)" that marks
/// the seven Poblacion barangays, so "Barangay 2 (Pob.)" reads "Barangay 2".
/// Any other suffix would stay.
///
/// Display only. Pickers, filters and anything sent to the server keep the
/// official name, which is what they match on.
String barangayDisplayName(String name) => name.replaceAll(RegExp(r'\s*\(Pob\.\)\s*$'), '').trim();

/// The short label lists and headers show: "Brgy. Tumpa", but "Barangay 2"
/// for Camalig's numbered Poblacion barangays, never "Brgy. Barangay 2".
String brgyLabel(String name) {
  final shown = barangayDisplayName(name);
  return shown.startsWith('Barangay ') ? shown : 'Brgy. $shown';
}

/// The long form papers and addresses use: "Barangay Tumpa", and
/// "Barangay 2 (Pob.)" as it is, never "Barangay Barangay 2 (Pob.)".
String barangayLong(String name) => name.startsWith('Barangay ') ? name : 'Barangay $name';
