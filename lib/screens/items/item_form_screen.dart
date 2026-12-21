import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../models/borrow_terms.dart';
import '../../models/item.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/image_service.dart';
import '../../services/location_service.dart';
import '../../theme.dart';
import '../../utils/constants.dart';
import '../../widgets/base64_image.dart';
import '../map/location_picker_screen.dart';

class ItemFormScreen extends StatefulWidget {
  final Item? item;
  const ItemFormScreen({super.key, this.item});

  @override
  State<ItemFormScreen> createState() => _ItemFormScreenState();
}

class _ItemFormScreenState extends State<ItemFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _value;
  late final TextEditingController _deposit;
  late final TextEditingController _maxDays;
  late final TextEditingController _conditions;
  final _tagInput = TextEditingController();
  late String _category;
  late List<String> _tags;
  String _image = '';
  double? _lat;
  double? _lng;
  bool _accepted = false;
  bool _saving = false;
  bool _processingImage = false;
  bool _locating = false;

  bool get _isEdit => widget.item != null;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _name = TextEditingController(text: item?.name ?? '');
    _description = TextEditingController(text: item?.description ?? '');
    final terms = item?.terms ?? const BorrowTerms();
    _value = TextEditingController(
      text: terms.value == 0 ? '' : '${terms.value}',
    );
    _deposit = TextEditingController(
      text: terms.deposit == 0 ? '' : '${terms.deposit}',
    );
    _maxDays = TextEditingController(
      text: item == null ? '7' : '${terms.maxDays}',
    );
    _conditions = TextEditingController(text: terms.conditions);
    _category = item?.category ?? kCategories.first.name;
    _tags = List<String>.from(item?.tags ?? const []);
    _image = item?.imageBase64 ?? '';
    _lat = item?.lat;
    _lng = item?.lng;
    _accepted = _isEdit;
    if (!_isEdit) {
      final known = LocationService.current.value;
      if (known != null) {
        _lat = roughCoordinate(known.latitude);
        _lng = roughCoordinate(known.longitude);
      } else {
        _getLocation(silent: true);
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _value.dispose();
    _deposit.dispose();
    _maxDays.dispose();
    _conditions.dispose();
    _tagInput.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    setState(() => _processingImage = true);
    try {
      final data = await ImageService.pickWithChooser(context);
      if (data != null && mounted) setState(() => _image = data);
    } catch (e) {
      if (mounted) showSnack(context, 'เลือกรูปไม่สำเร็จ: $e', error: true);
    } finally {
      if (mounted) setState(() => _processingImage = false);
    }
  }

  Future<void> _getLocation({bool silent = false}) async {
    setState(() => _locating = true);
    try {
      final pos = await LocationService.roughPosition();
      if (mounted) {
        setState(() {
          _lat = pos.lat;
          _lng = pos.lng;
        });
      }
    } catch (e) {
      if (!silent && mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  BorrowTerms _terms() {
    int parse(TextEditingController c, int fallback) =>
        int.tryParse(c.text.replaceAll(',', '').trim()) ?? fallback;
    return BorrowTerms(
      value: parse(_value, 0),
      deposit: parse(_deposit, 0),
      maxDays: parse(_maxDays, BorrowTerms.defaultMaxDays),
      conditions: _conditions.text.trim(),
    );
  }

  String? _amountProblem(String? v) {
    final t = (v ?? '').replaceAll(',', '').trim();
    if (t.isEmpty) return null;
    final n = int.tryParse(t);
    if (n == null || n < 0) return 'กรอกเป็นตัวเลขจำนวนเต็ม';
    if (n > 1000000) return 'ไม่เกิน 1,000,000 บาท';
    return null;
  }

  Widget _termsSection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.handshake_outlined, color: AppColors.primary),
                SizedBox(width: 8),
                Text(
                  'เงื่อนไขการยืม',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'ผู้ยืมต้องกดยอมรับเงื่อนไขนี้ก่อนส่งคำขอ ระบบจะเก็บไว้เป็นข้อตกลง',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _value,
                    keyboardType: TextInputType.number,
                    validator: _amountProblem,
                    decoration: const InputDecoration(
                      labelText: 'มูลค่าของ (บาท)',
                      hintText: 'ไม่ระบุก็ได้',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _deposit,
                    keyboardType: TextInputType.number,
                    validator: _amountProblem,
                    decoration: const InputDecoration(
                      labelText: 'มัดจำเงินสด (บาท)',
                      hintText: '0 = ไม่มี',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _maxDays,
              keyboardType: TextInputType.number,
              validator: (v) {
                final n = int.tryParse((v ?? '').trim());
                if (n == null || n < 1 || n > 90) return 'กรอก 1-90 วัน';
                return null;
              },
              decoration: const InputDecoration(
                labelText: 'ยืมได้นานสุด (วัน)',
                prefixIcon: Icon(Icons.event_available_rounded),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _conditions,
              maxLines: 3,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'เงื่อนไขเพิ่มเติม',
                hintText:
                    'เช่น ถ้าชำรุดต้องซ่อมหรือชดใช้ตามสภาพ, ห้ามใช้กลางฝน',
                alignLabelWithHint: true,
              ),
            ),
            const Text(
              'มัดจำรับเป็นเงินสดตอนส่งมอบ แอพไม่มีระบบโอนเงิน '
              'อย่าให้ผู้ยืมโอนเงินก่อนเจอกัน',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickOnMap() async {
    final picked = await LocationPickerScreen.open(
      context,
      title: 'ปักหมุดตำแหน่งของ',
      initial: _lat != null && _lng != null ? LatLng(_lat!, _lng!) : null,
    );
    if (picked != null && mounted) {
      setState(() {
        _lat = roughCoordinate(picked.latitude);
        _lng = roughCoordinate(picked.longitude);
      });
    }
  }

  void _addTag(String raw) {
    final parts = raw
        .split(RegExp(r'[,\s#]+'))
        .map((t) => t.trim().toLowerCase())
        .where((t) => t.isNotEmpty);
    setState(() {
      for (final t in parts) {
        if (!_tags.contains(t) && _tags.length < 10) {
          _tags.add(t.length > 20 ? t.substring(0, 20) : t);
        }
      }
    });
    _tagInput.clear();
  }

  Future<void> _save() async {
    if (_tagInput.text.trim().isNotEmpty) _addTag(_tagInput.text);
    if (!_formKey.currentState!.validate()) return;
    if (_image.isEmpty) {
      showSnack(context, 'กรุณาเพิ่มรูปภาพของ', error: true);
      return;
    }
    final banned = findBannedKeyword(
      '${_name.text} ${_description.text} ${_tags.join(' ')}',
    );
    if (banned != null) {
      showSnack(
        context,
        'ไม่อนุญาตให้ลงของผิดกฎหมายหรือของอันตราย (พบคำว่า "$banned")',
        error: true,
      );
      return;
    }
    if (!_accepted) {
      showSnack(
        context,
        'กรุณายืนยันว่าไม่ใช่ของผิดกฎหมายหรือของอันตราย',
        error: true,
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final data = <String, dynamic>{
        'name': _name.text.trim(),
        'description': _description.text.trim(),
        'category': _category,
        'tags': _tags,
        'imageBase64': _image,
        'lat': _lat,
        'lng': _lng,
        ..._terms().toMap(),
      };
      if (_isEdit) {
        await FirestoreService.updateItem(widget.item!.id, data);
      } else {
        final me = await FirestoreService.getUser(AuthService.uid);
        await FirestoreService.addItem({
          ...data,
          'ownerId': AuthService.uid,
          'ownerName': me.name,
        });
      }
      if (mounted) {
        Navigator.pop(context);
        showSnack(context, _isEdit ? 'บันทึกการแก้ไขแล้ว' : 'ลงของเรียบร้อย');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, 'บันทึกไม่สำเร็จ: $e', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'แก้ไขรายการ' : 'ลงของให้ยืม')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            GestureDetector(
              onTap: _processingImage ? null : _pickImage,
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.4),
                      width: 1.5,
                    ),
                  ),
                  child: _processingImage
                      ? const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(),
                              SizedBox(height: 12),
                              Text('กำลังย่อขนาดรูป...'),
                            ],
                          ),
                        )
                      : _image.isEmpty
                      ? const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_a_photo_rounded,
                              size: 48,
                              color: AppColors.primary,
                            ),
                            SizedBox(height: 8),
                            Text(
                              'แตะเพื่อถ่ายรูปหรือเลือกรูป',
                              style: TextStyle(color: AppColors.textMuted),
                            ),
                          ],
                        )
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            Base64Image(
                              data: _image,
                              borderRadius: BorderRadius.circular(19),
                            ),
                            Positioned(
                              right: 10,
                              bottom: 10,
                              child: FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 40),
                                ),
                                onPressed: _pickImage,
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('เปลี่ยนรูป'),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _name,
              maxLength: 60,
              decoration: const InputDecoration(
                labelText: 'ชื่อของ',
                hintText: 'เช่น สว่านไฟฟ้า, เต็นท์ 4 คน',
              ),
              validator: (v) => (v == null || v.trim().length < 2)
                  ? 'กรุณากรอกชื่อของ'
                  : null,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _description,
              maxLines: 4,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'รายละเอียด',
                hintText: 'สภาพของ อุปกรณ์ที่ให้มาด้วย เงื่อนไขการยืม',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'หมวดหมู่'),
              items: kCategories
                  .map(
                    (c) => DropdownMenuItem(
                      value: c.name,
                      child: Row(
                        children: [
                          Icon(c.icon, size: 20, color: AppColors.primary),
                          const SizedBox(width: 10),
                          Text(c.name),
                        ],
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() => _category = v ?? _category),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _tagInput,
              textInputAction: TextInputAction.done,
              onSubmitted: _addTag,
              decoration: InputDecoration(
                labelText: 'แท็ก (สูงสุด 10)',
                hintText: 'พิมพ์แล้วกด Enter เช่น ไฟฟ้า, ซ่อมบ้าน',
                prefixIcon: const Icon(Icons.tag_rounded),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.add_circle_rounded),
                  onPressed: () => _addTag(_tagInput.text),
                ),
              ),
            ),
            if (_tags.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _tags
                    .map(
                      (t) => InputChip(
                        label: Text('#$t'),
                        onDeleted: () => setState(() => _tags.remove(t)),
                      ),
                    )
                    .toList(),
              ),
            ],
            const SizedBox(height: 16),
            _termsSection(),
            const SizedBox(height: 16),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.primary.withValues(
                        alpha: 0.12,
                      ),
                      child: const Icon(
                        Icons.location_on_rounded,
                        color: AppColors.primary,
                      ),
                    ),
                    title: const Text('ตำแหน่งโดยประมาณ'),
                    subtitle: Text(
                      _lat == null
                          ? 'ยังไม่ระบุ (คนอื่นจะไม่เห็นระยะทาง)'
                          : 'บันทึกแบบคร่าว ๆ รัศมีประมาณ 1 กม. '
                                'เพื่อความเป็นส่วนตัว',
                    ),
                    trailing: _lat == null
                        ? null
                        : IconButton(
                            tooltip: 'ลบตำแหน่ง',
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => setState(() {
                              _lat = null;
                              _lng = null;
                            }),
                          ),
                  ),
                  if (_lat != null && _lng != null)
                    GestureDetector(
                      onTap: _pickOnMap,
                      child: SizedBox(
                        height: 150,
                        child: AbsorbPointer(
                          child: FlutterMap(
                            key: ValueKey('$_lat,$_lng'),
                            options: MapOptions(
                              initialCenter: LatLng(_lat!, _lng!),
                              initialZoom: 13,
                            ),
                            children: [
                              TileLayer(
                                urlTemplate:
                                    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                userAgentPackageName:
                                    'com.yumkandai.yum_kan_dai',
                              ),
                              CircleLayer(
                                circles: [
                                  CircleMarker(
                                    point: LatLng(_lat!, _lng!),
                                    radius: 600,
                                    useRadiusInMeter: true,
                                    color: AppColors.primary.withValues(
                                      alpha: 0.2,
                                    ),
                                    borderColor: AppColors.primary,
                                    borderStrokeWidth: 2,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 44),
                            ),
                            onPressed: _locating ? null : () => _getLocation(),
                            icon: _locating
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.my_location_rounded),
                            label: const Text('ใช้ GPS'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 44),
                            ),
                            onPressed: _pickOnMap,
                            icon: const Icon(Icons.push_pin_rounded),
                            label: const Text('ปักหมุดบนแผนที่'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              value: _accepted,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: (v) => setState(() => _accepted = v ?? false),
              title: const Text(
                'ฉันยืนยันว่าของชิ้นนี้ไม่ผิดกฎหมายและไม่เป็นอันตราย',
                style: TextStyle(fontSize: 14),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _saving || _processingImage ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : Text(_isEdit ? 'บันทึกการแก้ไข' : 'ลงของ'),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
