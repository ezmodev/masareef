// Merging two copies of the data, one from this device and one from Drive.
//
// The data is split into small named parts: a transaction, a payment, a goal without its movements.
// Every part remembers when it last changed. The newer change wins, part by part, so two devices
// can both be used offline. A stamp without a part means that the part was deleted.
import 'dart:convert';
import 'dart:math';

import 'domain.dart';

typedef Stamps = Map<String, int>;
typedef Parts = Map<String, Object?>;

const _in = '\u001f'; // separates the pieces of a part's name, and cannot be typed
const _children = {'goals': 'moves', 'installments': 'payments', 'loans': 'payments'};
const _lists = ['txs', 'recurring', 'budgets', 'goals', 'gold', 'installments', 'loans'];
const _price = 'settings${_in}price';
const _lead = 'settings${_in}lead';
const _pool = 'settings${_in}pool';

Parts split(AppData d) {
  final parts = <String, Object?>{
    _price: [d.goldPrice, d.goldPriceDate],
    _lead: d.leadDays,
    _pool: d.pool,
  };
  final json = d.toJson();
  for (final list in _lists) {
    for (final r in (json[list] as List).cast<Json>()) {
      final key = '$list$_in${r['id'] ?? r['category']}';
      parts[key] = r;
      if (_children[list] case final child?) {
        for (final c in (r.remove(child) as List).cast<Json>()) {
          parts['$key$_in${c['id']}'] = c;
        }
      }
    }
  }
  return parts;
}

AppData join(Parts parts) {
  final json = <String, dynamic>{for (final list in _lists) list: <Json>[]};
  final parents = <String, Json>{};
  for (final MapEntry(:key, :value) in parts.entries) {
    final names = key.split(_in);
    if (names.length != 2 || names[0] == 'settings') continue;
    final r = {...value as Json};
    if (_children[names[0]] case final child?) r[child] = <Json>[];
    (json[names[0]] as List).add(parents[key] = r);
  }
  for (final MapEntry(:key, :value) in parts.entries) {
    final names = key.split(_in);
    if (names.length != 3) continue;
    // A payment whose loan was deleted on the other device goes with it.
    (parents['${names[0]}$_in${names[1]}']?[_children[names[0]]] as List?)?.add(value);
  }
  // Oldest first on every device, so "the last payment" means the same one everywhere.
  for (final p in parents.values) {
    for (final list in [p['payments'], p['moves']]) {
      if (list is! List) continue;
      final order = {for (final (i, x) in list.indexed) x: i};
      list.sort((a, b) => a['date'] != b['date'] ? (a['date'] as String).compareTo(b['date'] as String) : order[a]! - order[b]!);
    }
  }
  final [price, priceDate] = parts[_price] as List? ?? [0, ''];
  return AppData.fromJson({...json, 'version': 1, 'goldPrice': price, 'goldPriceDate': priceDate, 'leadDays': parts[_lead] ?? 3, 'pool': parts[_pool] ?? 0});
}

/// How many months a recurring entry has written follows from the calendar, so it is not a change the user made.
String _content(String key, Object? value) => jsonEncode(key.startsWith('recurring$_in') ? ({...value as Json}..remove('done')) : value);

/// The parts that differ between [before] and [after], with what they held before.
Parts changes(AppData before, AppData after) {
  final a = split(before);
  final b = split(after);
  return {
    for (final key in {...a.keys, ...b.keys})
      if (a.containsKey(key) != b.containsKey(key) || _content(key, a[key]) != _content(key, b[key])) key: a[key],
  };
}

Stamps stamp(Stamps stamps, Iterable<String> keys, int now) => {
  ...stamps,
  // Always later than the stamp it replaces, even when this device's clock is behind.
  for (final key in keys) key: max(now, (stamps[key] ?? 0) + 1),
};

Set<String> deletedTxs(AppData d, Stamps stamps) {
  final have = {for (final t in d.txs) t.id};
  return {
    for (final key in stamps.keys)
      if (key.split(_in) case ['txs', final id] when !have.contains(id)) id,
  };
}

/// One copy of the data with the time of every change.
class Copy {
  const Copy(this.data, this.stamps);
  factory Copy.fromJson(Object? raw) {
    if (raw case {'format': 1, 'data': final Object data, 'stamps': final Map<String, dynamic> stamps}) {
      return Copy(AppData.fromJson(data), {
        for (final e in stamps.entries) e.key: e.value is num ? (e.value as num).toInt() : throw const FormatException('stamp'),
      });
    }
    throw const FormatException('not a masareef copy');
  }
  final AppData data;
  final Stamps stamps;
  Json toJson() => {'format': 1, 'data': data.toJson(), 'stamps': stamps};

  /// The same whichever side it is asked from, so all devices end up equal.
  Copy merge(Copy other) {
    final a = split(data);
    final b = split(other.data);
    final parts = <String, Object?>{};
    for (final key in {...a.keys, ...b.keys}) {
      final ta = stamps[key] ?? 0;
      final tb = other.stamps[key] ?? 0;
      final inA = a.containsKey(key);
      final inB = b.containsKey(key);
      final bool first;
      if (ta != tb) {
        first = ta > tb;
      } else if (inA != inB) {
        first = inA;
      } else {
        first = _content(key, a[key]).compareTo(_content(key, b[key])) >= 0;
      }
      if (!(first ? inA : inB)) continue;
      var value = first ? a[key] : b[key];
      if (inA && inB && key.startsWith('recurring$_in')) {
        final (x, y) = (a[key] as Json, b[key] as Json);
        if (x['start'] == y['start']) value = {...value as Json, 'done': max(x['done'] as int, y['done'] as int)};
      }
      parts[key] = value;
    }
    return Copy(join(parts), {
      for (final key in {...stamps.keys, ...other.stamps.keys}) key: max(stamps[key] ?? 0, other.stamps[key] ?? 0),
    });
  }

  /// Equal content, in whatever order.
  bool same(Copy other) {
    String text(Copy c) {
      final parts = split(c.data);
      final keys = {...parts.keys, ...c.stamps.keys}.toList()..sort();
      return [for (final k in keys) '$k ${c.stamps[k] ?? 0} ${jsonEncode(parts[k])}'].join('\n');
    }

    return text(this) == text(other);
  }
}
