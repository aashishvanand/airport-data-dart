import 'dart:math';

import 'airport.dart';
import 'airport_search.dart';

// Lowercase letters whose canonical decomposition (NFD) is an ASCII letter plus
// combining marks, generated from the Unicode database: _foldFrom[i] -> _foldTo[i].
const _foldFrom =
    'àáâãäåçèéêëìíîïñòóôõöùúûüýÿāăąćĉċčďēĕėęěĝğġģĥĩīĭįĵķĺļľńņňōŏőŕŗřśŝşšţťũūŭůűųŵŷźżžơưǎǐǒǔǖǘǚǜǟǡǧǩǫǭǰǵǹǻȁȃȅȇȉȋȍȏȑȓȕȗșțȟȧȩȫȭȯȱȳḁḃḅḇḉḋḍḏḑḓḕḗḙḛḝḟḡḣḥḧḩḫḭḯḱḳḵḷḹḻḽḿṁṃṅṇṉṋṍṏṑṓṕṗṙṛṝṟṡṣṥṧṩṫṭṯṱṳṵṷṹṻṽṿẁẃẅẇẉẋẍẏẑẓẕẖẗẘẙạảấầẩẫậắằẳẵặẹẻẽếềểễệỉịọỏốồổỗộớờởỡợụủứừửữựỳỵỷỹ';
const _foldTo =
    'aaaaaaceeeeiiiinooooouuuuyyaaaccccdeeeeegggghiiiijklllnnnooorrrssssttuuuuuuwyzzzouaiouuuuuaagkoojgnaaaeeiioorruusthaeooooyabbbcdddddeeeeefghhhhhiikkkllllmmmnnnnoooopprrrrsssssttttuuuuuvvwwwwwxxyzzzhtwyaaaaaaaaaaaaeeeeeeeeiioooooooooooouuuuuuuyyyy';

final Map<int, String> _fold = () {
  final from = _foldFrom.runes.toList();
  return {for (var i = 0; i < from.length; i++) from[i]: _foldTo[i]};
}();

// Latin letters that canonical decomposition does not split.
const _transliterations = {
  'ø': 'o', 'ł': 'l', 'ß': 'ss', 'đ': 'd', 'æ': 'ae', //
  'œ': 'oe', 'ð': 'd', 'þ': 'th', 'ı': 'i',
};

/// Lowercases, strips diacritics ("Zürich" -> "zurich"), folds letters that do not
/// decompose ("Tromsø" -> "tromso"), and collapses everything that is not a-z or 0-9
/// into single spaces. Matches airport-data-js.
String normalizeText(String value) {
  final out = StringBuffer();
  var pendingSpace = false;
  void write(String s) {
    if (pendingSpace && out.isNotEmpty) out.write(' ');
    pendingSpace = false;
    out.write(s);
  }

  for (final rune in value.toLowerCase().runes) {
    if (rune >= 0x300 && rune <= 0x36f) continue; // combining mark
    if ((rune >= 0x61 && rune <= 0x7a) || (rune >= 0x30 && rune <= 0x39)) {
      write(String.fromCharCode(rune));
      continue;
    }
    final char = String.fromCharCode(rune);
    final replacement = _transliterations[char] ?? _fold[rune];
    if (replacement != null) {
      write(replacement);
    } else {
      pendingSpace = true;
    }
  }
  return out.toString();
}

/// Strips qualifiers from a municipality: "Paris (Orly, Val-de-Marne)" -> "Paris".
String cityBase(String city) => city.split(RegExp(r'[(,]')).first.trim();

/// Former, English and local city names that differ from the stored municipality,
/// mapped to IATA city codes. Keys are normalized.
const cityAliases = <String, List<String>>{
  // Former names
  'bangalore': ['BLR'], 'bombay': ['BOM'], 'madras': ['MAA'],
  'calcutta': ['CCU'], 'poona': ['PNQ'], 'trivandrum': ['TRV'],
  'cochin': ['COK'], 'peking': ['BJS'], 'canton': ['CAN'], 'saigon': ['SGN'],
  'rangoon': ['RGN'], 'kiev': ['IEV'], 'leningrad': ['LED'],
  // English names where the data uses a local or district name
  'delhi': ['DEL'], 'goa': ['GOI', 'GOX'], 'athens': ['ATH'],
  'brussels': ['BRU'], 'taipei': ['TPE'], 'nagoya': ['NGO'], 'macau': ['MFM'],
  'macao': ['MFM'], 'florence': ['FLR'], 'venice': ['VCE'], 'naples': ['NAP'],
  'cologne': ['CGN'], 'saint petersburg': ['LED'], 'st petersburg': ['LED'],
  'rio': ['RIO'],
  // Local names where the data uses the English name
  'roma': ['ROM'], 'milano': ['MIL'], 'moskva': ['MOW'], 'wien': ['VIE'],
  'praha': ['PRG'], 'lisboa': ['LIS'], 'geneve': ['GVA'], 'bruxelles': ['BRU'],
  'munchen': ['MUC'], 'koln': ['CGN'],
};

class _Key {
  _Key(this.name, this.nameTokens, this.city, this.cityBase);

  final String name;
  final List<String> nameTokens;
  final String city;
  final String cityBase;
}

/// A scored match: dataset index, score and match type.
class Scored {
  Scored(this.index, this.score, this.matchType);

  final int index;
  double score;
  SearchMatchType matchType;
}

/// Precomputed search keys, importance scores and city indexes for a dataset.
class SearchIndex {
  SearchIndex(this.airports) {
    for (var i = 0; i < airports.length; i++) {
      final a = airports[i];
      final name = normalizeText(a.airport);
      final key = _Key(
        name,
        name.split(' ').where((t) => t.isNotEmpty).toList(growable: false),
        normalizeText(a.city),
        normalizeText(cityBase(a.city)),
      );
      _keys.add(key);
      _importance.add(importanceScore(a));
      if (a.city.isNotEmpty) {
        if (key.city.isNotEmpty) (_byCity[key.city] ??= []).add(i);
        if (key.cityBase.isNotEmpty && key.cityBase != key.city) {
          (_byCity[key.cityBase] ??= []).add(i);
        }
      }
      if (a.cityCode.isNotEmpty) (_byCityCode[a.cityCode] ??= []).add(i);
    }
  }

  final List<Airport> airports;
  final List<_Key> _keys = [];
  final List<double> _importance = [];
  final Map<String, List<int>> _byCity = {};
  final Map<String, List<int>> _byCityCode = {};

  /// Normalized airport name at [index].
  String normalizedName(int index) => _keys[index].name;

  /// Tie-breaker: large scheduled airports first, then IATA-coded, then longer runways.
  static double importanceScore(Airport a) {
    var score = a.iata.isNotEmpty ? 15.0 : 0.0;
    final runway = int.tryParse(a.runwayLength);
    if (runway != null && runway > 0) {
      score += (runway < 16000 ? runway : 16000) / 1000;
    }
    switch (a.type) {
      case 'large_airport':
        score += 60;
      case 'medium_airport':
        score += 30;
      case 'small_airport':
        score += 10;
      case 'closed':
        score -= 100;
      default:
        score -= 10;
    }
    if (a.scheduledService) score += 40;
    return score;
  }

  /// Airports at [indices], major airports first, keeping order for ties.
  List<Airport> sortedByImportance(List<int> indices) {
    final positions = List<int>.generate(indices.length, (i) => i);
    positions.sort((x, y) {
      final byScore = _importance[indices[y]].compareTo(
        _importance[indices[x]],
      );
      return byScore != 0 ? byScore : x.compareTo(y);
    });
    return [for (final p in positions) airports[indices[p]]];
  }

  /// Airports for a normalized city key (plus aliases), major airports first.
  List<Airport> byCity(String key) {
    final seen = <int>{};
    final indices = <int>[];
    final fromAliases = [
      for (final code in cityAliases[key] ?? const <String>[])
        ...?_byCityCode[code],
    ];
    for (final i in [...?_byCity[key], ...fromAliases]) {
      if (seen.add(i)) indices.add(i);
    }
    return sortedByImportance(indices);
  }

  /// Airports for an uppercase IATA city code, major airports first.
  List<Airport> byCityCode(String code) =>
      sortedByImportance(_byCityCode[code] ?? const []);

  /// Levenshtein distance with an early exit once it exceeds [max].
  static int boundedEditDistance(String a, String b, int max) {
    if ((a.length - b.length).abs() > max) return max + 1;
    var prev = List<int>.generate(b.length + 1, (j) => j);
    var curr = List<int>.filled(b.length + 1, 0);
    for (var i = 1; i <= a.length; i++) {
      curr[0] = i;
      var rowMin = curr[0];
      for (var j = 1; j <= b.length; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        var v = prev[j] + 1;
        if (curr[j - 1] + 1 < v) v = curr[j - 1] + 1;
        if (prev[j - 1] + cost < v) v = prev[j - 1] + cost;
        curr[j] = v;
        if (v < rowMin) rowMin = v;
      }
      if (rowMin > max) return max + 1;
      final tmp = prev;
      prev = curr;
      curr = tmp;
    }
    return prev[b.length];
  }

  /// Shared ranking for search and autocomplete. [countryCode] must be uppercase.
  List<Scored> rank(
    String query, {
    required int limit,
    bool scheduledOnly = false,
    List<String>? types,
    String? countryCode,
    bool fuzzy = true,
  }) {
    final q = normalizeText(query);
    if (q.length < 2) return [];
    final upper = query.trim().toUpperCase();
    final qTokens = q.split(' ');
    final maxEdits = q.length >= 8 ? 2 : (q.length >= 4 ? 1 : 0);
    final typeFilter = (types == null || types.isEmpty)
        ? null
        : types.map((t) => t.trim().toLowerCase()).toSet();

    bool passes(Airport a) {
      if (scheduledOnly && !a.scheduledService) return false;
      if (typeFilter != null && !typeFilter.contains(a.type.toLowerCase())) {
        return false;
      }
      if (countryCode != null && a.countryCode != countryCode) return false;
      return true;
    }

    final matchedCityCodes = <String>{...?cityAliases[q]};
    final scored = <Scored>[];

    // Multi-word typos ("john f kenedy"): every query word must match some name
    // word, as a prefix (0 edits) or within the word's own typo budget, and the
    // summed edits must stay within the whole query's budget.
    final tokenDistances = <String, int>{};
    int tokenDistance(String token, String target) {
      return tokenDistances.putIfAbsent('$token $target', () {
        if (target.startsWith(token)) return 0;
        final budget = token.length >= 8 ? 2 : (token.length >= 4 ? 1 : 0);
        final d = boundedEditDistance(token, target, budget);
        return d > budget ? maxEdits + 1 : d;
      });
    }

    int multiTokenDistance(List<String> nameTokens) {
      var total = 0;
      for (final t in qTokens) {
        var best = maxEdits + 1;
        for (final n in nameTokens) {
          final d = tokenDistance(t, n);
          if (d < best) best = d;
          if (best == 0) break;
        }
        total += best;
        if (total > maxEdits) return maxEdits + 1;
      }
      return total;
    }

    for (var i = 0; i < airports.length; i++) {
      final a = airports[i];
      if (!passes(a)) continue;
      final key = _keys[i];
      final hasCity = key.city.isNotEmpty;
      var score = -1.0;
      var matchType = SearchMatchType.name;

      if (a.iata.isNotEmpty && a.iata == upper) {
        score = 10000;
        matchType = SearchMatchType.iata;
      } else if (a.icao.isNotEmpty && a.icao == upper) {
        score = 9500;
        matchType = SearchMatchType.icao;
      } else if (a.cityCode.isNotEmpty &&
          a.cityCode == upper &&
          upper.length == 3) {
        score = 9000;
        matchType = SearchMatchType.cityCode;
      } else if (hasCity && (key.city == q || key.cityBase == q)) {
        score = 8000;
        matchType = SearchMatchType.city;
        if (a.cityCode.isNotEmpty && a.type != 'closed') {
          matchedCityCodes.add(a.cityCode);
        }
      } else if (hasCity && key.city.startsWith(q)) {
        score = 7000;
        matchType = SearchMatchType.city;
      } else if (key.name.startsWith(q)) {
        score = 6500;
        matchType = SearchMatchType.name;
      } else if (qTokens.every(
        (t) => key.nameTokens.any((n) => n.startsWith(t)),
      )) {
        score = 5000;
        matchType = SearchMatchType.name;
      } else if (key.name.contains(q)) {
        score = 4000;
        matchType = SearchMatchType.name;
      } else if (hasCity && key.city.contains(q)) {
        score = 4000;
        matchType = SearchMatchType.city;
      } else if (a.iata.isNotEmpty &&
          q.length == 2 &&
          a.iata.startsWith(upper)) {
        score = 3000;
        matchType = SearchMatchType.iata;
      } else if (a.icao.isNotEmpty &&
          upper.length >= 3 &&
          a.icao.startsWith(upper)) {
        score = 3000;
        matchType = SearchMatchType.icao;
      } else if (fuzzy && maxEdits > 0) {
        var best = maxEdits + 1;
        if (hasCity) best = boundedEditDistance(q, key.city, maxEdits);
        if (best > 0) {
          if (qTokens.length == 1) {
            for (final token in key.nameTokens) {
              final d = boundedEditDistance(q, token, maxEdits);
              if (d < best) best = d;
              if (best <= 1) break;
            }
          } else {
            best = min(best, multiTokenDistance(key.nameTokens));
          }
        }
        if (best <= maxEdits) {
          score = 1000.0 - best * 200;
          matchType = SearchMatchType.fuzzy;
        }
      }

      if (score < 0) continue;
      scored.add(Scored(i, score + _importance[i], matchType));
    }

    // Metro expansion: an exact city match ("new york") also pulls in the other
    // airports of that city's IATA metro code (EWR is listed under "Newark" but
    // belongs to NYC).
    if (matchedCityCodes.isNotEmpty) {
      final byIndex = {for (final s in scored) s.index: s};
      for (final code in matchedCityCodes) {
        for (final i in _byCityCode[code] ?? const <int>[]) {
          if (!passes(airports[i])) continue;
          final score = 8000 + _importance[i];
          final existing = byIndex[i];
          if (existing != null) {
            if (existing.score < score) {
              existing.score = score;
              existing.matchType = SearchMatchType.cityCode;
            }
            continue;
          }
          final entry = Scored(i, score, SearchMatchType.cityCode);
          scored.add(entry);
          byIndex[i] = entry;
        }
      }
    }

    scored.sort((x, y) {
      final byScore = y.score.compareTo(x.score);
      return byScore != 0 ? byScore : x.index.compareTo(y.index);
    });
    return scored.length > limit ? scored.sublist(0, limit) : scored;
  }
}

/// Retired IANA zone names and their current names. Resolved before looking up
/// a zone, so the reported zone is current even if the database drops an alias.
const Map<String, String> legacyTimeZones = {
  'America/Godthab': 'America/Nuuk',
  'America/Pangnirtung': 'America/Iqaluit',
  'America/Rainy_River': 'America/Winnipeg',
  'America/Thunder_Bay': 'America/Toronto',
  'America/Nipigon': 'America/Toronto',
  'America/Yellowknife': 'America/Edmonton',
  'America/Montreal': 'America/Toronto',
  'America/Santa_Isabel': 'America/Tijuana',
  'America/Buenos_Aires': 'America/Argentina/Buenos_Aires',
  'America/Indianapolis': 'America/Indiana/Indianapolis',
  'Europe/Kiev': 'Europe/Kyiv',
  'Europe/Uzhgorod': 'Europe/Kyiv',
  'Europe/Zaporozhye': 'Europe/Kyiv',
  'Asia/Calcutta': 'Asia/Kolkata',
  'Asia/Katmandu': 'Asia/Kathmandu',
  'Asia/Rangoon': 'Asia/Yangon',
  'Asia/Saigon': 'Asia/Ho_Chi_Minh',
  'Asia/Dacca': 'Asia/Dhaka',
  'Asia/Thimbu': 'Asia/Thimphu',
  'Asia/Ulan_Bator': 'Asia/Ulaanbaatar',
  'Asia/Choibalsan': 'Asia/Ulaanbaatar',
  'Asia/Chongqing': 'Asia/Shanghai',
  'Asia/Harbin': 'Asia/Shanghai',
  'Asia/Kashgar': 'Asia/Urumqi',
  'Atlantic/Faeroe': 'Atlantic/Faroe',
  'Australia/Currie': 'Australia/Hobart',
  'Pacific/Enderbury': 'Pacific/Kanton',
  'Pacific/Johnston': 'Pacific/Honolulu',
  'Pacific/Ponape': 'Pacific/Pohnpei',
  'Pacific/Truk': 'Pacific/Chuuk',
  'Africa/Asmera': 'Africa/Asmara',
};
