import 'dart:async';
import 'package:material_ui/material_ui.dart';

/// Widget Running Text (Marquee) Horizontal yang mengalir terus menerus
/// secara kontinu tanpa terputus (seamless continuous loop) untuk Smart TV Masjid.
///
/// Logika kerja:
/// - Satu unit teks diukur lebarnya secara presisi via GlobalKey.
/// - Widget mengkloning 4 unit teks berturut-turut secara horizontal.
/// - Scroll controller digerakkan halus setiap 33ms (~30 FPS) dengan kecepatan [pixelsPerSecond].
/// - Saat offset mencapai lebar 1 unit, controller seketika melompat balik
///   menggunakan modulo (`offset % unitWidth`).
/// - Hasilnya teks mengalir bersambung tanpa pernah ada jeda kosong atau loncatan visual.
class ContinuousMarquee extends StatefulWidget {
  final String text;
  final TextStyle style;
  final double pixelsPerSecond;
  final double separatorWidth;

  const ContinuousMarquee({
    super.key,
    required this.text,
    this.style = const TextStyle(color: Colors.white, fontSize: 14),
    this.pixelsPerSecond = 48.0,
    this.separatorWidth = 48.0,
  });

  @override
  State<ContinuousMarquee> createState() => _ContinuousMarqueeState();
}

class _ContinuousMarqueeState extends State<ContinuousMarquee> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _unitKey = GlobalKey();
  Timer? _timer;
  double _unitWidth = 0.0;

  @override
  void initState() {
    super.initState();
    _startMarquee();
  }

  void _startMarquee() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _measureUnit();
      _runTimer();
    });
  }

  void _measureUnit() {
    final ctx = _unitKey.currentContext;
    if (ctx != null && ctx.findRenderObject() is RenderBox) {
      final box = ctx.findRenderObject() as RenderBox;
      if (box.hasSize && box.size.width > 0) {
        _unitWidth = box.size.width;
      }
    }
  }

  void _runTimer() {
    _timer?.cancel();
    const intervalMs = 33; // 30 FPS smooth continuous animation
    final double step = widget.pixelsPerSecond * (intervalMs / 1000.0);

    _timer = Timer.periodic(const Duration(milliseconds: intervalMs), (_) {
      if (!mounted || !_scrollController.hasClients) return;
      if (_unitWidth <= 0) {
        _measureUnit();
        return;
      }

      double nextOffset = _scrollController.offset + step;
      if (nextOffset >= _unitWidth) {
        // Melompat balik secara seamless tepat pada siklus lebar unit teks
        nextOffset = nextOffset % _unitWidth;
        _scrollController.jumpTo(nextOffset);
      } else {
        _scrollController.jumpTo(nextOffset);
      }
    });
  }

  @override
  void didUpdateWidget(covariant ContinuousMarquee oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _unitWidth = 0.0;
      _timer?.cancel();
      _startMarquee();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String cleanText = widget.text.trim();
    if (cleanText.isEmpty) {
      return const SizedBox.shrink();
    }

    // Pastikan tidak ada duplikasi bullet di ujung sebelum ditambahkan separator
    if (cleanText.endsWith('•')) {
      cleanText = cleanText.substring(0, cleanText.length - 1).trim();
    }

    // Render 1 unit teks diakhiri pemisah " • " (spasi, •, dan spasi)
    Widget buildUnit({Key? key}) {
      return Container(
        key: key,
        child: Text(
          '$cleanText • ',
          style: widget.style,
        ),
      );
    }

    // Merender 4 unit berturut-turut untuk mengisi seluruh bentang horizontal TV tanpa celah
    return SingleChildScrollView(
      controller: _scrollController,
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          buildUnit(key: _unitKey),
          buildUnit(),
          buildUnit(),
          buildUnit(),
        ],
      ),
    );
  }
}

