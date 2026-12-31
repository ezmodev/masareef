import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'domain.dart';
import 'forms.dart';
import 'look.dart';
import 'store.dart';

Future<void> openEntry(BuildContext context, Store store, {Tx? tx}) {
  ScaffoldMessenger.of(context).removeCurrentSnackBar(); // it would cover the keypad
  return Navigator.push(context, MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => EntryScreen(store, tx: tx)));
}

const _keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '.', '0', 'del'];

/// The full-screen form for one income or expense.
class EntryScreen extends StatefulWidget {
  const EntryScreen(this.store, {super.key, this.tx});
  final Store store;
  final Tx? tx;
  @override
  State<EntryScreen> createState() => _EntryScreenState();
}

class _EntryScreenState extends State<EntryScreen> {
  late final tx = widget.tx;
  late bool income = tx?.income ?? false;
  late String amount = tx == null ? '' : amountToInput(tx!.amount);
  late String category = tx?.category ?? '';
  late String date = tx?.date ?? widget.store.today;
  late final note = TextEditingController(text: tx?.note);
  final custom = TextEditingController();
  late bool noting = note.text != '';
  bool adding = false, repeat = false, all = false, tried = false;

  @override
  void initState() {
    super.initState();
    custom.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    note.dispose();
    custom.dispose();
    super.dispose();
  }

  int? get value => parseAmount(amount);
  String get chosen => adding ? custom.text.trim() : category;
  String get problem => value == null ? 'اكتب المبلغ' : (chosen == '' ? (income ? 'اختار مصدر الدخل' : 'اختار البند') : '');

  void press(String key) => setState(() {
    if (key == 'del') {
      if (amount != '') amount = amount.substring(0, amount.length - 1);
    } else if (key == '.') {
      if (!amount.contains('.')) amount = '${amount == '' ? '0' : amount}.';
    } else if (!RegExp(r'\.\d\d$').hasMatch(amount) && amount.length < 9) {
      amount = amount == '0' ? key : amount + key;
    }
  });

  /// A real keyboard types the amount too, as long as no text field is in use.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!node.hasPrimaryFocus || event is KeyUpEvent) return KeyEventResult.ignored;
    final digit = '٠١٢٣٤٥٦٧٨٩'.indexOf(event.character ?? ' ');
    final key = event.logicalKey == LogicalKeyboardKey.backspace ? 'del' : (digit >= 0 ? '$digit' : event.character);
    if (event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      save();
    } else if (_keys.contains(key)) {
      press(key!);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void save() {
    if (problem != '') return setState(() => tried = true);
    final next = Tx(id: tx?.id ?? newId(), income: income, amount: value!, date: date, category: chosen, note: note.text.trim());
    final rule = Recurring(id: newId(), income: income, amount: next.amount, category: chosen, note: next.note, start: date, done: 1);
    final store = widget.store;
    AppData change(AppData d) => d.change(txs: d.txs.put(next), recurring: repeat ? [...d.recurring, rule] : null);
    bool over(AppData d) => budgetLines(d, monthOf(date)).any((b) => b.category == chosen && b.over);
    final crossed = !income && over(change(store.data)) && !over(store.data);
    Navigator.pop(context);
    store.update(change, income ? 'اتسجل الدخل' : (crossed ? 'اتسجل المصروف، وعدّيت ميزانية $chosen' : 'اتسجل المصروف'));
  }

  @override
  Widget build(BuildContext context) {
    final color = income ? const Color(0xff0c7f54) : brand;
    final c = context.c;
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        body: Focus(
          autofocus: true,
          onKeyEvent: _onKey,
          child: LayoutBuilder(
            builder: (context, space) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: space.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [_head(color, space.maxHeight), _choices(c), _keypad(c, space.maxHeight)],
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: ColoredBox(
          color: c.bg,
          child: Padding(
            padding: EdgeInsets.fromLTRB(side, 8, side, 16 + MediaQuery.paddingOf(context).bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 6,
              children: [
                if (tried && problem != '') Semantics(liveRegion: true, child: T(problem, size: 14, color: c.bad, align: TextAlign.center)),
                Btn(tx != null ? 'احفظ التعديل' : (income ? 'سجّل الدخل' : 'سجّل المصروف'), save, tall: 58, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _head(Color color, double height) => ColoredBox(
    color: color,
    child: Padding(
      padding: EdgeInsets.fromLTRB(side, 14 + MediaQuery.paddingOf(context).top, side, 0),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: Column(
          children: [
            Top(
              tx == null ? 'حركة جديدة' : 'تعديل الحركة',
              onBack: () => Navigator.pop(context),
              end: [
                if (tx case final old?)
                  Tap(
                    onTap: () {
                      Navigator.pop(context);
                      widget.store.update((d) => d.change(txs: d.txs.drop(old.id)), 'اتحذفت الحركة');
                    },
                    child: const Padding(padding: EdgeInsets.all(10), child: T('حذف', weight: 600)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: const Color(0x57040f0b), borderRadius: BorderRadius.circular(16)),
              child: Row(
                spacing: 4,
                children: [
                  for (final (v, text) in const [(false, 'مصروف'), (true, 'دخل')])
                    Expanded(
                      child: Tap(
                        selected: v == income,
                        radius: 12,
                        color: v == income ? Colors.white : null,
                        onTap: () => setState(() {
                          if (v == income) return;
                          income = v;
                          category = '';
                          adding = false;
                        }),
                        child: SizedBox(
                          height: 44,
                          child: Center(child: T(text, weight: 600, color: v == income ? night : Colors.white)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(
              height: (height * 0.13).clamp(68, 118),
              child: Semantics(
                label: 'المبلغ ${amount == '' ? '0' : amount} جنيه',
                excludeSemantics: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    spacing: 10,
                    children: [
                      Text(
                        amount == '' ? '0' : amount,
                        textDirection: TextDirection.ltr,
                        style: TextStyle(fontSize: 56, height: 1.1, fontWeight: FontWeight.w700, color: Colors.white.withValues(alpha: amount == '' ? 0.55 : 1)),
                      ),
                      const T('جنيه', size: 18),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _tile(Pic pic, String text, bool on, VoidCallback onTap) => Tap(
    onTap: onTap,
    selected: on,
    radius: 15,
    color: on ? goldColor : context.c.panel,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: on ? night : context.c.ink),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 6,
          children: [
            PicIcon(pic, size: 21),
            Flexible(child: T(text, size: 14, height: 1.2, lines: 2, align: TextAlign.center)),
          ],
        ),
      ),
    ),
  );

  Widget _extra(String text, bool on, VoidCallback onTap, {Pic? pic}) => Tap(
    onTap: onTap,
    selected: on,
    radius: 15,
    color: on ? goldColor : null,
    border: on ? goldColor : context.c.off,
    child: SizedBox(
      height: 48,
      child: DefaultTextStyle.merge(
        style: TextStyle(color: on ? night : context.c.ink),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 5,
          children: [
            if (pic != null) PicIcon(pic, size: 20),
            Flexible(child: T(text, size: 14, lines: 1)),
          ],
        ),
      ),
    ),
  );

  Widget _choices(Palette c) {
    // The five most used come first; the rest are behind "المزيد".
    final uses = <String, int>{};
    for (final t in widget.store.data.txs) {
      if (t.income == income) uses[t.category] = (uses[t.category] ?? 0) + 1;
    }
    final names = categoriesFor(widget.store.data, income);
    final order = {for (final (i, n) in names.indexed) n: i - 1000 * (uses[n] ?? 0)};
    names.sort((a, b) => order[a]! - order[b]!);
    final shown = all ? names : {...names.take(5), if (category != '') category}.toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(side, 18, side, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          GridView(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisExtent: 48, mainAxisSpacing: 8, crossAxisSpacing: 8),
            children: [
              for (final n in shown)
                _tile(categoryPic(n), n, !adding && n == category, () => setState(() {
                  category = n;
                  adding = false;
                })),
              if (all) _tile(Pic.plus, 'جديد', adding, () => setState(() => adding = true)) else _tile(Pic.list, 'المزيد', false, () => setState(() => all = true)),
            ],
          ),
          if (adding) TextField(controller: custom, autofocus: true, inputFormatters: [LengthLimitingTextInputFormatter(40)], decoration: InputDecoration(hintText: income ? 'اسم مصدر الدخل' : 'اسم البند')),
          Row(
            spacing: 8,
            children: [
              Expanded(flex: 4, child: DateButton(date, (d) => setState(() => date = d), outlined: true)),
              if (tx == null) Expanded(flex: 3, child: _extra('كل شهر', repeat, () => setState(() => repeat = !repeat), pic: Pic.repeat)),
              Expanded(flex: 3, child: _extra('ملاحظة', noting, () => setState(() => noting = !noting))),
            ],
          ),
          if (noting) TextField(controller: note, autofocus: tx == null, inputFormatters: [LengthLimitingTextInputFormatter(120)], decoration: const InputDecoration(hintText: 'اكتب ملاحظة')),
        ],
      ),
    );
  }

  Widget _keypad(Palette c, double height) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: side),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: GridView(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisExtent: ((height - 400) / 4).clamp(42, 66)),
        children: [
          for (final k in _keys)
            Tap(
              onTap: () => press(k),
              label: k == 'del' ? 'مسح رقم' : null,
              child: Center(child: k == 'del' ? const PicIcon(Pic.del) : T(k, size: 25, weight: 500)),
            ),
        ],
      ),
    ),
  );
}
