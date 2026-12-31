import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import 'domain.dart';
import 'drive.dart';
import 'look.dart';
import 'reminders.dart';
import 'screens.dart';
import 'store.dart';

class AlertsPanel extends StatelessWidget {
  const AlertsPanel(this.store, this.reminders, this.go, {super.key});
  final Store store;
  final Reminders reminders;
  final ValueChanged<Screen> go;
  @override
  Widget build(BuildContext context) {
    final list = alerts(store.data, store.today);
    return Sheet('التنبيهات', gap: 12, [
      if (list.isEmpty) const Soft('مفيش حاجة مستحقة قريب.', size: 16),
      Rows([
        for (final a in list)
          () {
            final (title, detail) = alertText(a);
            final due = a.due;
            return Row(
              spacing: 13,
              children: [
                Expanded(
                  child: Line(
                    disc: Disc(
                      a.level == AlertLevel.budget ? categoryPic(a.title) : (due == null ? Pic.budget : (due.kind == DueKind.installment ? Pic.phone : Pic.person)),
                      tone: a.days <= 2 ? Tone.warn : Tone.plain,
                    ),
                    title: title,
                    detail: detail,
                  ),
                ),
                Btn(due == null ? 'شوفها' : (due.kind == DueKind.lent ? 'استلمت' : 'ادفع'), () {
                  final outer = Navigator.of(context).context;
                  Navigator.pop(context);
                  due == null ? go(Screen.budget) : openPayment(outer, store, due);
                }),
              ],
            );
          }(),
      ]),
      if (Reminders.available)
        ValueListenableBuilder(
          valueListenable: reminders.allowed,
          builder: (context, allowed, _) => allowed
              ? Soft('الموبايل بيفكّرك الساعة 10 الصبح، ${leadText(store.data.leadDays)} ويوم المعاد، حتى والتطبيق مقفول.')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    Btn('فعّل إشعارات الموبايل', () async {
                      await reminders.ask();
                      if (!reminders.allowed.value) await reminders.openSettings();
                    }),
                    const Soft('عشان يفكّرك بالمواعيد حتى والتطبيق مقفول.'),
                  ],
                ),
        )
      else
        const Soft('التنبيهات بتظهر هنا. إشعارات الموبايل والتطبيق مقفول موجودة في نسخة الأندرويد.'),
    ]);
  }
}

String leadText(int days) => days == 0 ? 'يوم المعاد' : 'قبلها بـ${daysText(days)}';

(String, bool bad) syncText(Store s) {
  final at = s.syncedAt;
  final last = at == null ? '' : ' آخر مزامنة ${dayName(toDay(at))} الساعة ${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}.';
  return switch (s.sync) {
    SyncState.off => ('اربط حساب جوجل بتاعك، وبياناتك تتحفظ في مساحة خاصة بالتطبيق على درايف وتظهر على كل أجهزتك.', false),
    SyncState.busy => ('بيزامن…', false),
    SyncState.done => ('متزامن مع درايف.$last', false),
    SyncState.offline => ('مفيش اتصال. كل حاجة محفوظة هنا وهتتزامن لما النت يرجع.$last', false),
    SyncState.signIn => ('جوجل محتاج موافقتك تاني عشان المزامنة تكمل.$last', true),
    SyncState.failed => ('درايف رفض المزامنة (${s.driveStatus}). بياناتك محفوظة هنا.$last', true),
    SyncState.damaged => ('الملف اللي على درايف مش مقروء من النسخة دي، فمغيرناش فيه حاجة. حدّث التطبيق وجرّب تاني.', true),
  };
}

class SettingsPanel extends StatefulWidget {
  const SettingsPanel(this.store, {super.key});
  final Store store;
  @override
  State<SettingsPanel> createState() => _SettingsPanelState();
}

class _SettingsPanelState extends State<SettingsPanel> {
  String message = '';
  bool wiping = false;
  AppData? pendingRestore;
  Store get store => widget.store;

  Future<void> export() async {
    final name = 'masareef-${store.today}.json';
    final bytes = utf8.encode(const JsonEncoder.withIndent(' ').convert(store.data));
    try {
      final file = XFile.fromData(bytes, mimeType: 'application/json', name: name);
      if (kIsWeb) return await file.saveTo(name);
      await SharePlus.instance.share(ShareParams(files: [file], fileNameOverrides: [name]));
    } catch (e) {
      debugPrint('$e');
      if (mounted) setState(() => message = 'مقدرناش نطلع النسخة الاحتياطية.');
    }
  }

  Future<void> restore() async {
    try {
      // Phones often list a .json file under another type, so the content decides.
      final file = await openFile(acceptedTypeGroups: [if (kIsWeb) const XTypeGroup(extensions: ['json']) else const XTypeGroup(mimeTypes: ['*/*'])]);
      if (file == null) return;
      final next = AppData.fromJson(jsonDecode(await file.readAsString()));
      if (!mounted) return;
      if (store.syncing) {
        setState(() {
          pendingRestore = next;
          message = '';
        });
        return;
      }
      Navigator.pop(context);
      store.update((_) => next, 'رجعت بيانات النسخة الاحتياطية');
    } catch (e) {
      debugPrint('$e');
      if (mounted) setState(() => message = 'الملف ده مش نسخة احتياطية سليمة من التطبيق، وبياناتك زي ما هي.');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final (status, bad) = syncText(store);
      final lead = store.data.leadDays;
      return Sheet('الإعدادات', gap: 10, [
        const Heading('جوجل درايف'),
        if (!Drive.available && store.remote is Drive)
          const Soft('الربط بدرايف لسه مش متاح في نسخة الويب.')
        else ...[
          Semantics(liveRegion: true, child: T(status, size: 14, color: bad ? context.c.bad : context.c.soft)),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (store.sync == SyncState.off)
                Btn('اربط جوجل درايف', store.connect)
              else ...[
                if (store.sync == SyncState.signIn) Btn('وافق من جديد', store.connect) else Btn('زامن دلوقتي', store.sync == SyncState.busy ? null : store.syncNow, kind: Kind.secondary),
                Btn('فك الربط', store.disconnect, kind: Kind.danger),
              ],
            ],
          ),
        ],
        const Heading('فكّرني قبل المعاد بـ'),
        Chips(
          value: lead,
          options: [for (final n in ({0, 1, 2, 3, 5, 7, 14, lead}.toList()..sort())) (n, n == 0 ? 'يوم المعاد نفسه' : daysText(n))],
          onChange: (n) => store.update((d) => d.change(leadDays: n)),
        ),
        const Heading('النسخة الاحتياطية'),
        const Soft('تقدر كمان تطلع ملف بكل بياناتك، أو ترجع نسخة من التطبيق ده أو من نسخة الويب القديمة. الاسترجاع بيحل محل البيانات الموجودة.'),
        if (pendingRestore case final next?) ...[
          if (store.syncing) const Soft('المزامنة شغالة، فالاسترجاع هيوصل لدرايف ولكل أجهزتك ويحل محل البيانات الموجودة. لو عايز ترجعها هنا بس، فك الربط الأول.'),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              Btn('أيوه، استرجع النسخة', () {
                Navigator.pop(context);
                store.update((_) => next, 'رجعت بيانات النسخة الاحتياطية');
              }, kind: Kind.danger),
              Btn('لا', () => setState(() => pendingRestore = null), kind: Kind.secondary),
            ],
          ),
        ] else
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [Btn('طلّع نسخة', export, kind: Kind.secondary), Btn('استرجاع من ملف', restore, kind: Kind.secondary)],
          ),
        if (message != '') Semantics(liveRegion: true, child: Soft(message)),
        const Heading('مسح البيانات'),
        if (wiping) ...[
          if (store.syncing) const Soft('المزامنة شغالة، فالمسح هيوصل لدرايف ولكل أجهزتك. لو عايز تمسح من هنا بس، فك الربط الأول.'),
          Wrap(
            spacing: 10,
            children: [
              Btn('أيوه، امسح كل حاجة', () {
                Navigator.pop(context);
                store.update((_) => const AppData(), 'اتمسحت كل البيانات');
              }, kind: Kind.danger),
              Btn('لا', () => setState(() => wiping = false), kind: Kind.secondary),
            ],
          ),
        ] else
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Btn('مسح كل البيانات', () => setState(() => wiping = true), kind: Kind.danger),
          ),
      ]);
    },
  );
}
