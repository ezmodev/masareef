import 'package:flutter_test/flutter_test.dart';
import 'package:masareef/domain.dart';
import 'package:masareef/main.dart';
import 'package:masareef/reminders.dart';
import 'package:masareef/store.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  late Store store;
  late MemoryRemote drive;
  setUpAll(loadFont);

  Future<void> open(WidgetTester t, {bool sample = false, Size size = const Size(360, 700), double text = 1}) async {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1
      ..padding = const FakeViewPadding(top: 24, bottom: 16);
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    drive = MemoryRemote();
    store = Store(disk: MemoryDisk(), remote: drive, clock: () => DateTime(2026, 2, 10, 9));
    await store.load();
    if (sample) store.update((_) => AppData.fromJson(webBackupJson()));
    await t.pumpWidget(MasareefApp(store, Reminders(store)));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Object what, {bool last = false}) async {
    final found = what is Finder ? what : find.text(what as String);
    final one = last ? found.last : found.first;
    await t.ensureVisible(one);
    await t.pumpAndSettle();
    await t.tap(one);
    await t.pumpAndSettle();
  }

  Finder label(String s) => find.bySemanticsLabel(s);

  testWidgets('income that repeats, an expense over its budget, and undo', (t) async {
    await open(t);
    await tap(t, 'سجّل أول حركة');
    await tap(t, 'دخل');
    for (final k in '9000'.split('')) {
      await tap(t, k);
    }
    await tap(t, 'مرتب');
    await tap(t, 'كل شهر');
    await tap(t, 'سجّل الدخل');
    expect(store.data.recurring.single.next, '2026-03-10');

    store.update((d) => d.change(budgets: [Budget('مواصلات', 10000)]));
    await tap(t, label('حركة جديدة'));
    for (final k in ['1', '5', '0', '.', '5']) {
      await tap(t, k);
    }
    await tap(t, 'سجّل المصروف');
    expect(find.text('اختار البند'), findsOneWidget);
    await tap(t, 'مواصلات');
    await tap(t, 'سجّل المصروف');
    expect(find.textContaining('عدّيت ميزانية مواصلات'), findsOneWidget);
    expect(monthSummary(store.data, '2026-02').left, 884950);
    expect(find.textContaining('8,849.50'), findsWidgets);
    expect(find.textContaining('322'), findsOneWidget); // of 473 a day for 19 days, after 150.50
    await tap(t, 'تراجع');
    expect(store.data.txs.length, 1);
  });

  testWidgets('installments and gold loans through their forms', (t) async {
    await open(t);
    await tap(t, 'عليك وليك');
    await tap(t, 'أول قسط');
    final boxes = find.byType(TextField);
    await t.enterText(boxes.at(0), 'موبايل');
    await t.enterText(boxes.at(1), '1250');
    await t.enterText(boxes.at(2), '12');
    await t.enterText(boxes.at(3), '13');
    await tap(t, 'حفظ');
    expect(find.textContaining('أكتر من عدد الأقساط'), findsOneWidget);
    await t.enterText(boxes.at(3), '3');
    await tap(t, 'حفظ');
    await tap(t, label('دفعت قسط موبايل'));
    await tap(t, 'تسجيل الدفع');
    expect(store.data.installments.single.paid, 4);
    await tap(t, find.textContaining('الدفعات المسجلة'));
    await tap(t, 'إلغاء آخر دفعة');
    expect(store.data.installments.single.paid, 3);

    await tap(t, 'السلف');
    await tap(t, 'سلفة جديدة');
    await tap(t, 'دهب');
    await t.enterText(find.byType(TextField).at(0), 'منى');
    await t.enterText(find.byType(TextField).at(1), '4.25');
    await tap(t, 'حفظ');
    final loan = store.data.loans.single;
    expect((loan.karat, loan.amount, loan.mine), (21, 4250, true));
  });

  testWidgets('a plan keeps the savings back, and answers before buying', (t) async {
    await open(t, sample: true);
    await tap(t, 'الخطة');
    await tap(t, 'اعمل خطتك');
    await t.enterText(find.byType(TextField), '2500');
    await tap(t, 'امشي على التقسيمة دي');
    expect(store.data.pool, 465000);
    await tap(t, label('شيلت ادخار الشهر')); // 2,000 of the 2,500 is already saved
    await tap(t, 'شيلته', last: true);
    expect(store.data.goals.first.moves.last.amount, 50000);
    expect(planFor(store.data, store.today).toSave, 0);

    await t.pump(const Duration(seconds: 7)); // the message covers the button
    await t.pumpAndSettle();
    await tap(t, 'ينفع أشتري؟');
    await t.enterText(find.byType(TextField), '1500');
    await t.pumpAndSettle();
    expect(find.text('استنى ليوليو 2026'), findsOneWidget);
    await tap(t, 'كاش');
    await t.enterText(find.byType(TextField), '100');
    await t.pumpAndSettle();
    expect(find.text('ينفع'), findsOneWidget);
  });

  testWidgets('a plan can start with no savings, but only when zero is typed', (t) async {
    await open(t, sample: true);
    await tap(t, 'الخطة');
    await tap(t, 'اعمل خطتك');
    await t.enterText(find.byType(TextField), '');
    await tap(t, 'امشي على التقسيمة دي');
    expect(find.text('اكتب مبلغ الادخار، أو 0'), findsOneWidget);
    expect(store.data.pool, 0);
    await t.enterText(find.byType(TextField), '0');
    await tap(t, 'امشي على التقسيمة دي');
    expect(store.data.pool, 215000);
    await tap(t, 'غيّرها');
    expect(t.widget<TextField>(find.byType(TextField)).controller!.text, '0');
  });

  testWidgets('connecting Drive from the settings sends the data', (t) async {
    await open(t, sample: true);
    await tap(t, label('الإعدادات'));
    await tap(t, 'اربط جوجل درايف');
    expect(find.textContaining('متزامن مع درايف'), findsOneWidget);
    expect(drive.files.values.single, contains('خالتي منى'));
    await tap(t, 'مسح كل البيانات');
    expect(find.textContaining('لكل أجهزتك'), findsOneWidget);
    await tap(t, 'لا');
    await tap(t, 'فك الربط');
    expect(store.sync, SyncState.off);
    expect(store.data.loans, isNotEmpty);
  });

  // An overflow on any screen fails the test by itself.
  for (final (size, text) in [(const Size(320, 568), 1.35), (const Size(1200, 800), 1.0)]) {
    testWidgets('every screen fits ${size.width.toInt()} wide with text at $text', (t) async {
      await open(t, sample: true, size: size, text: text);
      store.update((d) => d.change(pool: 415000));
      await t.pumpAndSettle();
      for (final name in ['كل الحركات', 'الخطة', 'الميزانية', 'المتكررة', 'عليك وليك', 'السلف', 'الادخار', 'الرئيسية']) {
        await tap(t, name, last: name == 'الرئيسية');
      }
      for (final name in ['التنبيهات', 'الإعدادات']) {
        await tap(t, find.bySemanticsLabel(RegExp('^$name')));
        await tap(t, label('إغلاق'));
      }
      await tap(t, label('حركة جديدة'));
      await tap(t, 'المزيد');
      await tap(t, 'جديد');
    });
  }

  test('reminders come before, on and after the day, and skip what is paid', () {
    final d = AppData(
      leadDays: 3,
      installments: [
        Installment(id: 'i', name: 'موبايل', amount: 125000, count: 2, firstDue: '2026-02-12', payments: [Payment(id: 'p', amount: 125000, date: '2026-02-09')]),
      ],
      loans: [Loan(id: 'l', mine: false, person: 'محمود', karat: 0, amount: 100, date: '2026-01-01', due: '2026-02-11')],
    );
    final list = remindersFor(d, DateTime(2026, 2, 10, 9));
    expect(list.map((r) => (toDay(r.at), r.title)), [
      ('2026-02-11', 'ليك عند محمود النهارده'),
      ('2026-02-12', 'ليك عند محمود متأخر يوم'),
      ('2026-03-09', 'قسط موبايل بعد 3 أيام'),
      ('2026-03-12', 'قسط موبايل النهارده'),
      ('2026-03-13', 'قسط موبايل متأخر يوم'),
    ]);
    expect(list.first.at.hour, 10);
  });
}
