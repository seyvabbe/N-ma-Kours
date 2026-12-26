import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

const FirebaseOptions kFbOptions = FirebaseOptions(
  apiKey: 'AIzaSyCrzEkjlSElVo8mLXhIYD8M0FFwhu-LxuA',
  authDomain: 'nema-kours.firebaseapp.com',
  projectId: 'nema-kours',
  storageBucket: 'nema-kours.firebasestorage.app',
  messagingSenderId: '225649832879',
  appId: '1:225649832879:web:15fc3ea3376d0a0dc0f55a',
);

const Color kBg = Color(0xFFF1E9D6);
const Color kInk = Color(0xFF1C2036);
const Color kPri = Color(0xFF1F2A5A);
const Color kAcc = Color(0xFFE3A72F);
const Color kMut = Color(0xFF6D6A60);
const Color kOk = Color(0xFF2E7D5B);
const Color kRed = Color(0xFFC0392B);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
  } catch (_) {
    await Firebase.initializeApp(options: kFbOptions);
  }
  runApp(AdminApp());
}

String normPhone(String p) {
  String d = p.replaceAll(RegExp(r'[^0-9]'), '');
  if (d.startsWith('00222')) d = d.substring(2);
  if (d.length == 8) d = '222$d';
  return d;
}

class AdminApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'النعمة كورس – الإدارة',
      theme: ThemeData(
        scaffoldBackgroundColor: kBg,
        primaryColor: kPri,
        colorScheme: const ColorScheme.light(primary: kPri, secondary: kAcc),
      ),
      builder: (ctx, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child ?? const SizedBox()),
      home: AdminHome(),
    );
  }
}

class AdminHome extends StatefulWidget {
  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  final _db = FirebaseFirestore.instance;
  final List<StreamSubscription> _subs = [];

  List<Map<String, dynamic>> _drivers = [];
  List<Map<String, dynamic>> _rides = [];
  List<Map<String, dynamic>> _topups = [];
  List<Map<String, dynamic>> _pres = [];
  Map<String, dynamic> _cfg = {};
  int _tab = 0;

  // متغيرات الإعدادات لمنع تصفير الحقول أثناء التحديث
  int _scVal = 10;
  int _slVal = 30;
  double _smVal = 1.0;
  int _sxVal = 60;

  @override
  void initState() {
    super.initState();
    _subs.add(_db.collection('drivers').snapshots().listen((q) {
      if (mounted) setState(() => _drivers = q.docs.map((d) => d.data()).toList());
    }));
    _subs.add(_db.collection('rides').snapshots().listen((q) {
      if (!mounted) return;
      final l = q.docs.map((d) => d.data()).toList();
      l.sort((a, b) => ((b['t'] ?? 0) as num).compareTo((a['t'] ?? 0) as num));
      setState(() => _rides = l);
    }));
    _subs.add(_db.collection('topups').snapshots().listen((q) {
      if (mounted) setState(() => _topups = q.docs.map((d) => d.data()).toList());
    }));
    _subs.add(_db.collection('presence').snapshots().listen((q) {
      if (mounted) setState(() => _pres = q.docs.map((d) => d.data()).toList());
    }));
    _subs.add(_db.collection('settings').doc('main').snapshots().listen((snap) {
      if (!mounted) return;
      final data = snap.data() ?? {};
      setState(() {
        _cfg = data;
        _scVal = (data['com'] as num?)?.toInt() ?? 10;
        _slVal = (data['low'] as num?)?.toInt() ?? 30;
        _smVal = (data['mult'] as num?)?.toDouble() ?? 1.0;
        _sxVal = (data['custom'] as num?)?.toInt() ?? 60;
      });
    }));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  int get _com => _cfg['com'] as int? ?? 10;
  int get _low => _cfg['low'] as int? ?? 30;
  bool _onl(String id) => _pres.any((p) => p['id'] == id && p['online'] == true);

  int _cm(Map<String, dynamic> r) {
    final price = ((r['price'] ?? 0) as num).toInt();
    return price - ((price * (1 - _com / 100)).round());
  }

  int _bal(String id) {
    int t = 0;
    for (final x in _topups) {
      if (x['driverId'] == id) t += ((x['amount'] ?? 0) as num).toInt();
    }
    int spent = 0;
    for (final r in _rides) {
      if (r['status'] == 'done' && r['cancelled'] != true && r['driverId'] == id) {
        spent += _cm(r);
      }
    }
    return t - spent;
  }

  Color _balColor(int b) => b <= 0 ? kRed : (b < _low ? kAcc : kOk);

  Future<void> _showAddDriver() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final pin = TextEditingController();
    final car = TextEditingController();
    final plate = TextEditingController();
    String? msg;
    bool busy = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: const Text('إضافة كابتن', style: TextStyle(fontWeight: FontWeight.w800)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: name, decoration: const InputDecoration(labelText: 'الاسم الكامل')),
                TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'رقم الهاتف (مثال: 49144919)'),
                ),
                TextField(
                  controller: pin,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  maxLength: 12,
                  decoration: const InputDecoration(
                    labelText: 'الرمز السري (6 إلى 12 رقماً)',
                    counterText: '',
                  ),
                ),
                TextField(controller: car, decoration: const InputDecoration(labelText: 'نوع السيارة')),
                TextField(controller: plate, decoration: const InputDecoration(labelText: 'رقم اللوحة')),
                if (msg != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(msg!, style: const TextStyle(color: kRed, fontWeight: FontWeight.w700)),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: busy ? null : () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: kAcc,
                foregroundColor: kInk,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              onPressed: busy
                  ? null
                  : () async {
                      final id = normPhone(phone.text);
                      final n = name.text.trim();
                      final p = pin.text.trim();

                      if (n.isEmpty || id.length < 8) {
                        setS(() => msg = 'أدخل الاسم ورقم هاتف صحيح.');
                        return;
                      }
                      if (!RegExp(r'^\d{6,12}$').hasMatch(p)) {
                        setS(() => msg = 'الرمز السري يجب أن يكون من 6 إلى 12 رقماً فقط.');
                        return;
                      }
                      if (_drivers.any((d) => d['id'] == id)) {
                        setS(() => msg = 'هذا الرقم مسجل مسبقاً.');
                        return;
                      }

                      setS(() {
                        busy = true;
                        msg = 'جارٍ إنشاء الحساب…';
                      });

                      try {
                        final secApp = Firebase.apps.any((a) => a.name == 'sec')
                            ? Firebase.app('sec')
                            : await Firebase.initializeApp(name: 'sec', options: kFbOptions);
                        final secAuth = FirebaseAuth.instanceFor(app: secApp);
                        final email = '$id@nemakours.app';

                        final cred = await secAuth.createUserWithEmailAndPassword(
                          email: email,
                          password: p,
                        );
                        final uid = cred.user?.uid ?? '';
                        await secAuth.signOut();

                        await _db.collection('drivers').doc(id).set({
                          'id': id,
                          'name': n,
                          'phone': id,
                          'authEmail': email,
                          'car': car.text.trim(),
                          'plate': plate.text.trim(),
                          'status': 'active',
                          'uid': uid,
                          't': DateTime.now().millisecondsSinceEpoch,
                        });

                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);

                        if (mounted) {
                          await showDialog(
                            context: context,
                            builder: (c) => AlertDialog(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                              title: const Text('تم إنشاء الحساب ✅', style: TextStyle(fontWeight: FontWeight.w800)),
                              content: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('أعطِ هذه البيانات للكابتن ليسجل الدخول:'),
                                  const SizedBox(height: 12),
                                  SelectableText('رقم الهاتف: $id', style: const TextStyle(fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 6),
                                  SelectableText('بريد الدخول: $email', style: const TextStyle(fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 6),
                                  SelectableText('الرمز السري: $p', style: const TextStyle(fontWeight: FontWeight.w800, color: kOk, fontSize: 16)),
                                ],
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () {
                                    Clipboard.setData(ClipboardData(
                                      text: 'بريد الدخول: $email\nالرمز السري: $p',
                                    ));
                                    Navigator.pop(c);
                                  },
                                  child: const Text('نسخ البيانات'),
                                ),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(backgroundColor: kOk, foregroundColor: Colors.white),
                                  onPressed: () => Navigator.pop(c),
                                  child: const Text('تم'),
                                ),
                              ],
                            ),
                          );
                        }
                      } on FirebaseAuthException catch (e) {
                        String err = 'تعذر الإنشاء: ${e.code}';
                        if (e.code == 'email-already-in-use') {
                          err = 'هذا الرقم له حساب دخول قديم في Firebase Authentication. احذفه من Firebase ← Authentication ← Users ثم أعد المحاولة.';
                        } else if (e.code == 'operation-not-allowed') {
                          err = 'فعّل Email/Password من Firebase Console ← Authentication ← Sign-in method.';
                        } else if (e.code == 'weak-password') {
                          err = 'الرمز السري ضعيف جداً.';
                        }
                        setS(() {
                          busy = false;
                          msg = err;
                        });
                      } catch (e) {
                        setS(() {
                          busy = false;
                          msg = 'خطأ: $e';
                        });
                      }
                    },
              child: Text(busy ? 'جارٍ…' : 'إنشاء الحساب'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showTopup(Map<String, dynamic> d) async {
    final amt = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text('شحن رصيد ${d['name'] ?? ''}'),
        content: TextField(
          controller: amt,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'المبلغ بالأوقية'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: kOk, foregroundColor: Colors.white),
            onPressed: () async {
              final a = int.tryParse(amt.text.trim()) ?? 0;
              if (a <= 0) return;
              await _db.collection('topups').add({
                'driverId': d['id'],
                'amount': a,
                't': DateTime.now().millisecondsSinceEpoch,
              });
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('شحن'),
          ),
        ],
      ),
    );
  }

  Widget _card({required Widget child}) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [BoxShadow(color: Color(0x110E1633), blurRadius: 16, offset: Offset(0, 4))],
        ),
        child: child,
      );

  Widget _overview() {
    final done = _rides.where((r) => r['status'] == 'done' && r['cancelled'] != true).toList();
    final active = _rides.where((r) => r['status'] != 'done').toList();
    final sales = done.fold<int>(0, (s, r) => s + ((r['price'] ?? 0) as num).toInt());
    final coms = done.fold<int>(0, (s, r) => s + _cm(r));

    Widget kpi(String t, String v) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t, style: const TextStyle(color: kMut, fontSize: 12)),
                const SizedBox(height: 6),
                Text(v, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: kPri)),
              ],
            ),
          ),
        );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(children: [kpi('إجمالي الطلبات', '${_rides.length}'), const SizedBox(width: 10), kpi('رحلات نشطة', '${active.length}')]),
        const SizedBox(height: 10),
        Row(children: [kpi('المبيعات', '$sales أ'), const SizedBox(width: 10), kpi('العمولات', '$coms أ')]),
        const SizedBox(height: 10),
        Row(children: [
          kpi('كابتنات متصلون', '${_drivers.where((d) => _onl(d['id'].toString())).length}/${_drivers.length}'),
          const SizedBox(width: 10),
          kpi('ملغاة', '${_rides.where((r) => r['cancelled'] == true).length}'),
        ]),
        const SizedBox(height: 16),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('رحلات نشطة الآن', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: kPri)),
              const SizedBox(height: 8),
              if (active.isEmpty)
                const Text('لا توجد رحلات نشطة.', style: TextStyle(color: kMut))
              else
                ...active.map((r) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('${r['from']} ← ${r['to']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${r['price']} أ · ${r['driver'] ?? 'بانتظار كابتن'}'),
                      trailing: TextButton(
                        onPressed: () async {
                          await _db.collection('rides').doc(r['id']).update({
                            'status': 'done',
                            'cancelled': true,
                            'rated': true,
                          });
                        },
                        child: const Text('إلغاء', style: TextStyle(color: kRed)),
                      ),
                    )),
            ],
          ),
        ),
      ],
    );
  }

  Widget _driversTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ..._drivers.map((d) {
          final id = d['id'].toString();
          final b = _bal(id);
          return _card(
            child: Row(
              children: [
                Icon(Icons.circle, size: 12, color: _onl(id) ? kOk : Colors.grey),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(d['name'] ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      Text('${d['car'] ?? ''} ${d['plate'] ?? ''} · +$id', style: const TextStyle(color: kMut, fontSize: 12)),
                      if (d['authEmail'] != null)
                        Text('${d['authEmail']}', style: const TextStyle(color: kMut, fontSize: 11), textDirection: TextDirection.ltr),
                      if (d['status'] != 'active')
                        const Text('موقوف', style: TextStyle(color: kRed, fontSize: 12, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: _balColor(b), borderRadius: BorderRadius.circular(14)),
                      child: Text('$b أ', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(onPressed: () => _showTopup(d), child: const Text('شحن')),
                        TextButton(
                          onPressed: () async {
                            final next = d['status'] == 'active' ? 'suspended' : 'active';
                            await _db.collection('drivers').doc(id).update({'status': next});
                          },
                          child: Text(d['status'] == 'active' ? 'إيقاف' : 'تفعيل'),
                        ),
                        TextButton(
                          onPressed: () async {
                            if (await showDialog<bool>(
                                  context: context,
                                  builder: (c) => AlertDialog(
                                    title: const Text('حذف الكابتن؟'),
                                    content: const Text('ملاحظة: احذف حسابه أيضاً من Firebase Authentication إذا أردت إعادة إضافته لاحقاً.'),
                                    actions: [
                                      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
                                      TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('حذف', style: TextStyle(color: kRed))),
                                    ],
                                  ),
                                ) ??
                                false) {
                              await _db.collection('drivers').doc(id).delete();
                            }
                          },
                          child: const Text('حذف', style: TextStyle(color: kRed)),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          );
        }),
        if (_drivers.isEmpty)
          _card(child: const Text('لا يوجد كباتن بعد.', style: TextStyle(color: kMut))),
      ],
    );
  }

  Widget _ridesTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: _rides.map((r) {
        final st = r['status'] ?? 'requested';
        final can = r['cancelled'] == true;
        return _card(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${r['from']} ← ${r['to']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    Text('${r['cname'] ?? 'زبون'}${r['driver'] != null && r['driver'].toString().isNotEmpty ? ' · ${r['driver']}' : ''}',
                        style: const TextStyle(color: kMut, fontSize: 12)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${r['price']} أ', style: const TextStyle(fontWeight: FontWeight.w800, color: kPri)),
                  Text(can ? 'ملغاة' : (st == 'done' ? 'مكتملة' : (st == 'accepted' ? 'مقبولة' : (st == 'ongoing' ? 'جارية' : 'بانتظار'))),
                      style: TextStyle(color: can ? kRed : kMut, fontSize: 12)),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _settingsTab() {
    final bool open = _cfg['open'] != false;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('إعدادات المنصة', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: kPri)),
              const SizedBox(height: 10),
              TextFormField(
                initialValue: '$_scVal',
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'عمولة المنصة (%)'),
                onChanged: (v) => _scVal = int.tryParse(v) ?? 10,
              ),
              TextFormField(
                initialValue: '$_slVal',
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'حد تنبيه الرصيد (أوقية)'),
                onChanged: (v) => _slVal = int.tryParse(v) ?? 30,
              ),
              TextFormField(
                initialValue: '$_smVal',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'معامل السعر (1 = عادي)'),
                onChanged: (v) => _smVal = double.tryParse(v) ?? 1.0,
              ),
              TextFormField(
                initialValue: '$_sxVal',
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'سعر المكان اليدوي (أوقية)'),
                onChanged: (v) => _sxVal = int.tryParse(v) ?? 60,
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: kAcc, foregroundColor: kInk),
                onPressed: () async {
                  await _db.collection('settings').doc('main').set({
                    'com': _scVal,
                    'low': _slVal,
                    'mult': _smVal,
                    'custom': _sxVal,
                  }, SetOptions(merge: true));
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ الإعدادات')));
                  }
                },
                child: const Text('حفظ الإعدادات'),
              ),
            ],
          ),
        ),
        _card(
          child: SwitchListTile(
            title: const Text('استقبال الطلبات', style: TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(open ? 'الخدمة تعمل' : 'الخدمة متوقفة'),
            value: open,
            activeColor: kOk,
            onChanged: (v) async {
              await _db.collection('settings').doc('main').set({'open': v}, SetOptions(merge: true));
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['نظرة عامة', 'الكابتنات', 'الرحلات', 'الإعدادات'];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kBg,
        elevation: 0,
        title: Text(titles[_tab], style: const TextStyle(color: kPri, fontWeight: FontWeight.w800)),
        centerTitle: false,
      ),
      floatingActionButton: _tab == 1
          ? FloatingActionButton.extended(
              backgroundColor: kAcc,
              foregroundColor: kInk,
              onPressed: _showAddDriver,
              icon: const Icon(Icons.person_add),
              label: const Text('كابتن جديد', style: TextStyle(fontWeight: FontWeight.w800)),
            )
          : null,
      body: [_overview(), _driversTab(), _ridesTab(), _settingsTab()][_tab],
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard), label: 'نظرة عامة'),
          NavigationDestination(icon: Icon(Icons.directions_car), label: 'الكابتنات'),
          NavigationDestination(icon: Icon(Icons.route), label: 'الرحلات'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'الإعدادات'),
        ],
      ),
    );
  }
}
