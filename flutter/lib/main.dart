import 'dart:async';
import 'dart:math';

import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import 'domain.dart';
import 'entry.dart';
import 'look.dart';
import 'panels.dart';
import 'plan.dart';
import 'reminders.dart';
import 'screens.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final store = Store();
  await store.load();
  final reminders = Reminders(store);
  runApp(MasareefApp(store, reminders));
  unawaited(reminders.start().catchError((Object e) => debugPrint('$e')));
}

class MasareefApp extends StatelessWidget {
  const MasareefApp(this.store, this.reminders, {super.key});
  final Store store;
  final Reminders reminders;
  @override
  Widget build(BuildContext context) {
    DateFormat.useNativeDigitsByDefaultFor('ar', false); // the calendar shows 123 like the rest of the app
    return MaterialApp(
      title: 'مصاريف',
      debugShowCheckedModeBanner: false,
      theme: themeFor(Brightness.light),
      darkTheme: themeFor(Brightness.dark),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
      // One phone-width column, centred on larger screens.
      builder: (context, child) {
        final media = MediaQuery.of(context);
        final width = min(media.size.width, 480.0);
        return ColoredBox(
          color: context.c.panel,
          child: Center(
            child: SizedBox(
              width: width,
              child: MediaQuery(
                data: media.copyWith(size: Size(width, media.size.height), textScaler: media.textScaler.clamp(maxScaleFactor: 1.35)),
                child: child!,
              ),
            ),
          ),
        );
      },
      home: Home(store, reminders),
    );
  }
}

class Home extends StatefulWidget {
  const Home(this.store, this.reminders, {super.key});
  final Store store;
  final Reminders reminders;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  Store get store => widget.store;
  Screen screen = Screen.home;
  late String today = store.today;
  late String month = monthOf(today);
  late final StreamSubscription<Toast> _toasts;
  late final Timer _clock;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _toasts = store.toasts.listen(_show);
    _clock = Timer.periodic(const Duration(minutes: 1), (_) => _checkDay());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _toasts.cancel();
    _clock.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _checkDay();
    widget.reminders.check();
    if (store.syncing) store.syncNow();
  }

  /// Keeps today right when the app stays open past midnight.
  void _checkDay() {
    if (store.today == today) return;
    today = store.today;
    month = monthOf(today);
    store.newDay();
  }

  void _show(Toast toast) {
    final c = context.c;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: c.ink,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          duration: const Duration(seconds: 6),
          persist: false,
          content: T(toast.text, size: 15, color: c.bg),
          action: toast.undo == null ? null : SnackBarAction(label: 'تراجع', textColor: c.bg, onPressed: toast.undo!),
        ),
      );
  }

  void go(Screen next) {
    ScaffoldMessenger.of(context).clearSnackBars();
    setState(() => screen = next);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final count = alerts(store.data, today).length;
      Widget banner(String text, {bool bad = true, VoidCallback? onTap}) => Tap(
        onTap: onTap,
        color: bad ? const Color(0xffa32d14) : goldColor,
        radius: 0,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: side, vertical: 9),
          child: T(text, size: 14, color: bad ? Colors.white : night),
        ),
      );
      final shell = Shell(
        store: store,
        reminders: widget.reminders,
        month: month,
        setMonth: (m) => setState(() => month = m),
        go: go,
        buttons: [
          Round(Pic.bell, 'التنبيهات ($count)', () => openSheet(context, AlertsPanel(store, widget.reminders, go)), dot: count > 0),
          Round(Pic.gear, 'الإعدادات', () => openSheet(context, SettingsPanel(store))),
        ],
        banners: [
          if (store.unsaved) banner('الجهاز مش قادر يحفظ البيانات. أي حاجة تسجلها دلوقتي ممكن تضيع لما تقفل التطبيق.'),
          if (store.damaged) banner('البيانات المحفوظة مش سليمة ومقدرناش نقراها. احتفظنا بنسخة منها، وتقدر ترجع بياناتك من درايف أو من نسخة احتياطية في الإعدادات.'),
          if (store.sync == SyncState.signIn) banner('المزامنة مع درايف واقفة. اضغط هنا عشان تكمل.', bad: false, onTap: store.connect),
        ],
      );
      final dark = switch (screen) {
        Screen.loans => true,
        Screen.savings => false,
        _ => Theme.of(context).brightness == Brightness.dark,
      };
      return PopScope(
        canPop: screen == Screen.home,
        onPopInvokedWithResult: (popped, _) => popped ? null : go(Screen.home),
        child: AnnotatedRegion(
          value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(statusBarColor: Colors.transparent),
          child: Scaffold(
            body: KeyedSubtree(
              key: ValueKey(screen), // each screen starts at its top
              child: switch (screen) {
                Screen.home => HomeScreen(shell),
                Screen.list => ListScreen(shell),
                Screen.plan => PlanScreen(shell),
                Screen.budget => BudgetScreen(shell),
                Screen.recurring => RecurringScreen(shell),
                Screen.installments => InstallmentsScreen(shell),
                Screen.loans => LoansScreen(shell),
                Screen.savings => SavingsScreen(shell),
              },
            ),
            bottomNavigationBar: _bar(context),
          ),
        ),
      );
    },
  );

  Widget _bar(BuildContext context) {
    final c = context.c;
    Widget tab(Screen to, Screen also, String label, Pic pic) {
      final on = screen == to || screen == also || (to == Screen.plan && screen == Screen.recurring);
      final color = on ? c.blue : c.soft;
      return Expanded(
        child: Tap(
          onTap: () => go(to),
          selected: on,
          child: SizedBox(
            height: 56,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 3,
              children: [
                PicIcon(pic, color: color),
                MediaQuery.withNoTextScaling(
                  child: T(label, size: 13, weight: on ? 600 : 400, color: color, lines: 1),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: c.bg,
        border: Border(top: BorderSide(color: c.line)),
      ),
      padding: EdgeInsets.fromLTRB(10, 8, 10, 12 + MediaQuery.paddingOf(context).bottom),
      child: Row(
        children: [
          tab(Screen.home, Screen.list, 'الرئيسية', Pic.home),
          tab(Screen.plan, Screen.budget, 'الخطة', Pic.plan),
          Expanded(
            child: Center(
              heightFactor: 1,
              child: Tap(
                onTap: () => openEntry(context, store),
                label: 'حركة جديدة',
                radius: 29,
                color: c.ink,
                child: SizedBox.square(
                  dimension: 58,
                  child: Center(child: PicIcon(Pic.plus, size: 28, stroke: 2.2, color: c.bg)),
                ),
              ),
            ),
          ),
          tab(Screen.installments, Screen.loans, 'عليك وليك', Pic.debts),
          tab(Screen.savings, Screen.savings, 'الادخار', Pic.save),
        ],
      ),
    );
  }
}
