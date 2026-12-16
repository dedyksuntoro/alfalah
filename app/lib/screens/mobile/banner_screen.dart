import 'dart:convert';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../services/api_service.dart';
import '../../utils/app_theme.dart';

class BannerScreen extends StatefulWidget {
  const BannerScreen({super.key});

  @override
  State<BannerScreen> createState() => _BannerScreenState();
}

class _BannerScreenState extends State<BannerScreen> {
  bool _loading = true;
  List<dynamic> _banners = [];

  @override
  void initState() {
    super.initState();
    _loadBanners();
  }

  Future<void> _loadBanners() async {
    setState(() => _loading = true);
    try {
      final list = await ApiService.getBanners();
      if (!mounted) return;
      setState(() => _banners = list);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat daftar banner: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleTampilTv(Map<String, dynamic> item, bool value) async {
    final id = int.tryParse(item['id'].toString()) ?? 0;
    try {
      await ApiService.updateBanner(id, {'tampil_di_tv': value ? 1 : 0});
      await _loadBanners();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 1),
            content: Text(
              value
                  ? 'Banner ditampilkan di Smart TV!'
                  : 'Banner disembunyikan dari Smart TV.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memperbarui status TV: $e')),
        );
      }
    }
  }

  Future<void> _confirmDelete(Map<String, dynamic> item) async {
    final id = int.tryParse(item['id'].toString()) ?? 0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Banner TV?'),
        content: const Text('Yakin ingin menghapus gambar banner ini dari daftar?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await ApiService.deleteBanner(id);
      await _loadBanners();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text('Banner berhasil dihapus.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghapus banner: $e')),
        );
      }
    }
  }

  Future<void> _openFormDialog({Map<String, dynamic>? item}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _BannerFormSheet(item: item),
    );
    if (saved == true) {
      _loadBanners();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('Banner & Gambar TV'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Segarkan',
            onPressed: _loadBanners,
          ),
        ],
      ),
      floatingActionButton: ApiService.can('banner', action: 'create')
          ? FloatingActionButton.extended(
              onPressed: () => _openFormDialog(),
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_photo_alternate_rounded),
              label: const Text('Upload Banner TV'),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadBanners,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
                children: [
                  if (_banners.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 48),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppTheme.cardBorder),
                      ),
                      child: Column(
                        children: [
                          Icon(Icons.burst_mode_rounded,
                              size: 56, color: Colors.grey.shade400),
                          const SizedBox(height: 12),
                          const Text(
                            'Belum Ada Gambar / Banner TV',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Unggah poster pengumuman, jadwal kegiatan, atau infografis masjid berukuran 16:9 (1280×720 px) untuk ditampilkan pada slide Smart TV.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 13, color: AppTheme.textSecondary),
                          ),
                        ],
                      ),
                    )
                  else
                    ..._banners.map((raw) {
                      final b = raw as Map<String, dynamic>;
                      final id = int.tryParse(b['id'].toString()) ?? 0;
                      final tampilTv = b['tampil_di_tv'].toString() == '1';
                      final imgUrl = ApiService.getBannerImageUrl(
                        id,
                        cacheKey: b['updated_at']?.toString(),
                      );

                      return Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppTheme.cardBorder),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.03),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Preview Gambar 16:9
                            ClipRRect(
                              borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(15)),
                              child: AspectRatio(
                                aspectRatio: 16 / 9,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    Container(
                                      color: const Color(0xFF0F172A),
                                      child: Image.network(
                                        imgUrl,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) =>
                                            const Center(
                                          child: Icon(
                                            Icons.broken_image_outlined,
                                            color: Colors.white54,
                                            size: 42,
                                          ),
                                        ),
                                      ),
                                    ),
                                    // Badge Ukuran
                                    Positioned(
                                      top: 10,
                                      left: 10,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withValues(alpha: 0.7),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          '📐 ${b['ukuran'] ?? '${b['lebar']}x${b['tinggi']} px'}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      top: 10,
                                      right: 10,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: tampilTv
                                              ? AppTheme.primary
                                              : Colors.grey.shade700,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          tampilTv
                                              ? '● Tampil di TV'
                                              : 'Disembunyikan',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 8),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Row(
                                      children: [
                                        Switch(
                                          value: tampilTv,
                                          activeTrackColor: AppTheme.primary,
                                          onChanged: ApiService.can('banner',
                                                  action: 'update')
                                              ? (v) => _toggleTampilTv(b, v)
                                              : null,
                                        ),
                                        const SizedBox(width: 4),
                                        const Flexible(
                                          child: Text(
                                            'Tampilkan di Smart TV',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (ApiService.can('banner',
                                      action: 'update'))
                                    IconButton(
                                      icon: const Icon(
                                          Icons.flip_camera_ios_outlined,
                                          color: AppTheme.primary),
                                      tooltip: 'Ganti Gambar',
                                      onPressed: () =>
                                          _openFormDialog(item: b),
                                    ),
                                  if (ApiService.can('banner',
                                      action: 'delete'))
                                    IconButton(
                                      icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          color: AppTheme.danger),
                                      tooltip: 'Hapus Banner',
                                      onPressed: () => _confirmDelete(b),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }
}

class _BannerFormSheet extends StatefulWidget {
  final Map<String, dynamic>? item;

  const _BannerFormSheet({this.item});

  @override
  State<_BannerFormSheet> createState() => _BannerFormSheetState();
}

class _BannerFormSheetState extends State<_BannerFormSheet> {
  static const _deviceChannel = MethodChannel('masjid_alfalah/device');

  bool _tampilDiTv = true;
  final bool _autoFit16x9 = true;
  String _fitMode = 'cover'; // 'cover' (penuh 16:9) atau 'contain' (utuh dengan latar)

  Uint8List? _rawImageBytes;
  Uint8List? _processedBytes;
  String _mimeType = 'image/jpeg';
  int _origWidth = 0;
  int _origHeight = 0;
  int _finalWidth = 1280;
  int _finalHeight = 720;

  bool _processingImage = false;
  bool _saving = false;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    _tampilDiTv = (it?['tampil_di_tv'] ?? 1).toString() == '1';
  }

  bool get _isOrig16x9 {
    if (_origWidth <= 0 || _origHeight <= 0) return false;
    final ratio = _origWidth / _origHeight;
    return (ratio - (16.0 / 9.0)).abs() <= 0.04;
  }

  Future<void> _pickImage() async {
    setState(() => _errorMsg = null);
    try {
      final res = await _deviceChannel.invokeMapMethod<String, dynamic>('pickImage');
      if (res == null) return; // dibatalkan pengguna

      final bytes = res['bytes'] as Uint8List?;
      if (bytes == null || bytes.isEmpty) return;

      setState(() => _processingImage = true);

      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final img = frame.image;

      _rawImageBytes = bytes;
      _origWidth = img.width;
      _origHeight = img.height;

      await _rebuildProcessedImage();
    } catch (e) {
      if (mounted) {
        setState(() {
          _processingImage = false;
          _errorMsg = 'Gagal memuat gambar: $e';
        });
      }
    }
  }

  /// Menyesuaikan & mengompresi gambar ke ukuran standar TV 1280x720 (16:9 HD JPEG 85%)
  Future<void> _rebuildProcessedImage() async {
    if (_rawImageBytes == null) return;
    setState(() => _processingImage = true);

    try {
      // Gunakan kompresor native Android (JPEG 85% kualitas tinggi, ukuran file ringan ~100-220 KB)
      try {
        final compressedRes = await _deviceChannel.invokeMapMethod<String, dynamic>(
          'compressBanner',
          {
            'bytes': _rawImageBytes,
            'fitMode': _fitMode,
          },
        );
        if (compressedRes != null && compressedRes['bytes'] != null) {
          if (!mounted) return;
          setState(() {
            _processedBytes = compressedRes['bytes'] as Uint8List;
            _finalWidth = (compressedRes['width'] as int?) ?? 1280;
            _finalHeight = (compressedRes['height'] as int?) ?? 720;
            _mimeType = (compressedRes['mimeType'] as String?) ?? 'image/jpeg';
            _processingImage = false;
          });
          return;
        }
      } catch (_) {}

      if (!_autoFit16x9 && _isOrig16x9 && _origWidth <= 1920) {
        setState(() {
          _processedBytes = _rawImageBytes;
          _finalWidth = _origWidth;
          _finalHeight = _origHeight;
          _processingImage = false;
        });
        return;
      }

      const targetW = 1280;
      const targetH = 720;

      final codec = await ui.instantiateImageCodec(_rawImageBytes!);
      final frame = await codec.getNextFrame();
      final srcImg = frame.image;

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(
        recorder,
        Rect.fromLTWH(0, 0, targetW.toDouble(), targetH.toDouble()),
      );

      final bgPaint = Paint()..color = const Color(0xFF022C22);
      canvas.drawRect(
        Rect.fromLTWH(0, 0, targetW.toDouble(), targetH.toDouble()),
        bgPaint,
      );

      final srcW = srcImg.width.toDouble();
      final srcH = srcImg.height.toDouble();
      final dstW = targetW.toDouble();
      final dstH = targetH.toDouble();

      Rect srcRect;
      Rect dstRect;

      if (_fitMode == 'cover') {
        final scale = (dstW / srcW) > (dstH / srcH)
            ? (dstW / srcW)
            : (dstH / srcH);
        final scaledW = dstW / scale;
        final scaledH = dstH / scale;
        final dx = (srcW - scaledW) / 2.0;
        final dy = (srcH - scaledH) / 2.0;
        srcRect = Rect.fromLTWH(dx, dy, scaledW, scaledH);
        dstRect = Rect.fromLTWH(0, 0, dstW, dstH);
      } else {
        final scale = (dstW / srcW) < (dstH / srcH)
            ? (dstW / srcW)
            : (dstH / srcH);
        final drawW = srcW * scale;
        final drawH = srcH * scale;
        final dx = (dstW - drawW) / 2.0;
        final dy = (dstH - drawH) / 2.0;
        srcRect = Rect.fromLTWH(0, 0, srcW, srcH);
        dstRect = Rect.fromLTWH(dx, dy, drawW, drawH);
      }

      canvas.drawImageRect(
        srcImg,
        srcRect,
        dstRect,
        Paint()..filterQuality = FilterQuality.high,
      );

      final picture = recorder.endRecording();
      final outImg = await picture.toImage(targetW, targetH);
      final byteData =
          await outImg.toByteData(format: ui.ImageByteFormat.png);

      if (!mounted) return;
      setState(() {
        _processedBytes = byteData?.buffer.asUint8List() ?? _rawImageBytes;
        _finalWidth = targetW;
        _finalHeight = targetH;
        _mimeType = 'image/png';
        _processingImage = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _processedBytes = _rawImageBytes;
          _finalWidth = _origWidth;
          _finalHeight = _origHeight;
          _processingImage = false;
        });
      }
    }
  }

  Future<void> _submit() async {
    final isEdit = widget.item != null;
    if (!isEdit && _processedBytes == null) {
      setState(
          () => _errorMsg = 'Silakan pilih gambar banner terlebih dahulu.');
      return;
    }

    setState(() {
      _saving = true;
      _errorMsg = null;
    });

    try {
      final payload = <String, dynamic>{
        'judul': 'Banner TV',
        'tampil_di_tv': _tampilDiTv ? 1 : 0,
        'tampilkan_teks': 0,
        'status': 'aktif',
      };

      if (_processedBytes != null) {
        payload['image_base64'] = base64Encode(_processedBytes!);
        payload['mime_type'] = _mimeType;
        payload['lebar'] = _finalWidth;
        payload['tinggi'] = _finalHeight;
        final kb = (_processedBytes!.lengthInBytes / 1024).round();
        payload['ukuran'] = '${_finalWidth}x$_finalHeight px ($kb KB)';
      }

      if (isEdit) {
        final id = int.tryParse(widget.item!['id'].toString()) ?? 0;
        await ApiService.updateBanner(id, payload);
      } else {
        await ApiService.createBanner(payload);
      }

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _errorMsg = 'Gagal menyimpan banner: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.item != null;
    final existingId =
        isEdit ? (int.tryParse(widget.item!['id'].toString()) ?? 0) : 0;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 14,
        bottom: MediaQuery.of(context).viewInsets.bottom +
            MediaQuery.of(context).padding.bottom +
            16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isEdit ? 'Edit Banner TV' : 'Upload Banner Informasi TV',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () => Navigator.pop(context, false),
                ),
              ],
            ),
            const Text(
              'Standar ukuran layar TV: Landscape 16:9 (1280 × 720 px HD).',
              style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 14),

            // Area Pilih & Preview Gambar 16:9
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _processingImage ? null : _pickImage,
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.cardBorder, width: 1.5),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: _processingImage
                        ? const Center(
                            child: CircularProgressIndicator(
                                color: Colors.amberAccent),
                          )
                        : _processedBytes != null
                            ? Stack(
                                fit: StackFit.expand,
                                children: [
                                  Image.memory(_processedBytes!,
                                      fit: BoxFit.cover),
                                  Positioned(
                                    bottom: 8,
                                    right: 8,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: Colors.black87,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.flip_camera_ios_rounded,
                                              color: Colors.white, size: 14),
                                          SizedBox(width: 6),
                                          Text(
                                            'Ganti Gambar',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : isEdit
                                ? Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Image.network(
                                        ApiService.getBannerImageUrl(
                                          existingId,
                                          cacheKey: widget.item!['updated_at']
                                              ?.toString(),
                                        ),
                                        fit: BoxFit.cover,
                                      ),
                                      Positioned(
                                        bottom: 8,
                                        right: 8,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 6),
                                          decoration: BoxDecoration(
                                            color: Colors.black87,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: const Text(
                                            'Sentuh untuk Ganti Gambar',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  )
                                : Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.add_photo_alternate_outlined,
                                        color: AppTheme.accentLight,
                                        size: 42,
                                      ),
                                      const SizedBox(height: 8),
                                      const Text(
                                        'Sentuh untuk Pilih Gambar Banner',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Rekomendasi: 1280 × 720 px atau 1920 × 1080 px (16:9)',
                                        style: TextStyle(
                                          color: Colors.white
                                              .withValues(alpha: 0.7),
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                  ),
                ),
              ),
            ),

            // Info Dimensi & Penyesuaian Ukuran Otomatis
            if (_rawImageBytes != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _isOrig16x9 ? AppTheme.successBg : AppTheme.warningBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _isOrig16x9
                              ? Icons.check_circle_rounded
                              : Icons.crop_rotate_rounded,
                          size: 16,
                          color: _isOrig16x9
                              ? AppTheme.primary
                              : AppTheme.accent,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Siap tayang HD $_finalWidth×$_finalHeight px • Terkompresi ${((_processedBytes?.lengthInBytes ?? 0) / 1024).toStringAsFixed(0)} KB',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Text(
                          'Mode Ukuran TV: ',
                          style: TextStyle(
                              fontSize: 11, color: AppTheme.textSecondary),
                        ),
                        const SizedBox(width: 6),
                        ChoiceChip(
                          label: const Text('Penuh Layar (Cover 16:9)'),
                          selected: _fitMode == 'cover',
                          showCheckmark: false,
                          labelStyle: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: _fitMode == 'cover'
                                ? AppTheme.primary
                                : AppTheme.textSecondary,
                          ),
                          onSelected: (_) {
                            setState(() => _fitMode = 'cover');
                            _rebuildProcessedImage();
                          },
                        ),
                        const SizedBox(width: 6),
                        ChoiceChip(
                          label: const Text('Utuh (Contain 16:9)'),
                          selected: _fitMode == 'contain',
                          showCheckmark: false,
                          labelStyle: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: _fitMode == 'contain'
                                ? AppTheme.primary
                                : AppTheme.textSecondary,
                          ),
                          onSelected: (_) {
                            setState(() => _fitMode = 'contain');
                            _rebuildProcessedImage();
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text(
                'Langsung Tampilkan di Smart TV',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              value: _tampilDiTv,
              activeTrackColor: AppTheme.primary,
              onChanged: (v) => setState(() => _tampilDiTv = v),
            ),

            if (_errorMsg != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorMsg!,
                style: const TextStyle(color: AppTheme.danger, fontSize: 12),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: (_saving || _processingImage) ? null : _submit,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.cloud_upload_rounded),
                label: Text(
                  _saving
                      ? 'Menyimpan ke Server...'
                      : (isEdit ? 'Simpan Perubahan Banner' : 'Unggah Banner ke TV'),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
