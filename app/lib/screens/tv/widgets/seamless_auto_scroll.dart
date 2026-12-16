import 'dart:async';
import 'package:material_ui/material_ui.dart';

/// Widget auto-scroll vertikal terus menerus (seamless continuous infinite loop)
/// yang tidak terlihat patah / putus untuk tampilan Smart TV Masjid.
///
/// Logika kerja:
/// - Jika [itemCount] <= 1, ditampilkan statis tanpa scrolling.
/// - Jika [itemCount] >= 2, widget mengulang set item secara berkelanjutan (6 set).
/// - Scroll controller bergerak maju secara perlahan (kecepatan 24 px/detik, 30 FPS).
/// - Tinggi 1 set item asli diukur secara presisi. Begitu offset mencapai tinggi 1 set,
///   controller seketika `jumpTo(offset % singleSetHeight)` ke set awal. Karena item pada
///   posisi tersebut identik pixel demi pixel, pergerakan terlihat tanpa henti (seamless)
///   dan tidak pernah ada ruang kosong di bawah.
class SeamlessVerticalScroll extends StatefulWidget {
  final int itemCount;
  final Widget Function(BuildContext context, int index) itemBuilder;
  final double pixelsPerSecond;

  const SeamlessVerticalScroll({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.pixelsPerSecond = 24.0,
  });

  @override
  State<SeamlessVerticalScroll> createState() => _SeamlessVerticalScrollState();
}

class _SeamlessVerticalScrollState extends State<SeamlessVerticalScroll> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _firstSetKey = GlobalKey();
  Timer? _scrollTimer;
  double _singleSetHeight = 0.0;

  @override
  void initState() {
    super.initState();
    _initAutoScroll();
  }

  void _initAutoScroll() {
    if (widget.itemCount >= 2) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _measureHeight();
        _startTimer();
      });
    }
  }

  void _measureHeight() {
    final ctx = _firstSetKey.currentContext;
    if (ctx != null && ctx.findRenderObject() is RenderBox) {
      final box = ctx.findRenderObject() as RenderBox;
      if (box.hasSize && box.size.height > 0) {
        _singleSetHeight = box.size.height;
      }
    }
  }

  void _startTimer() {
    _scrollTimer?.cancel();
    // 30 fps smooth timer interval (33 ms)
    const intervalMs = 33;
    final double step = widget.pixelsPerSecond * (intervalMs / 1000.0);

    _scrollTimer = Timer.periodic(const Duration(milliseconds: intervalMs), (_) {
      if (!mounted || !_scrollController.hasClients) return;
      if (_singleSetHeight <= 0) {
        _measureHeight();
        return;
      }

      double nextOffset = _scrollController.offset + step;
      if (nextOffset >= _singleSetHeight) {
        // Melompat balik persis sebesar 1 set konten (seamless transition tanpa loncatan visual)
        nextOffset = nextOffset % _singleSetHeight;
        _scrollController.jumpTo(nextOffset);
      } else {
        _scrollController.jumpTo(nextOffset);
      }
    });
  }

  @override
  void didUpdateWidget(covariant SeamlessVerticalScroll oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemCount != widget.itemCount) {
      _singleSetHeight = 0.0;
      _scrollTimer?.cancel();
      _initAutoScroll();
    }
  }

  @override
  void dispose() {
    _scrollTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.itemCount <= 0) {
      return const SizedBox.shrink();
    }

    // Jika hanya 1 item, tampilkan statis tanpa scrolling
    if (widget.itemCount <= 1) {
      return ListView.builder(
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: widget.itemCount,
        itemBuilder: widget.itemBuilder,
      );
    }

    // Jika 2 item atau lebih, render 6 set berturut-turut untuk infinite loop tanpa jeda
    // Menggunakan 6 set menjamin maxScrollExtent selalu jauh melampaui tinggi 1 set pada semua resolusi TV
    const int repeatCount = 6;

    return SingleChildScrollView(
      controller: _scrollController,
      physics: const NeverScrollableScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: List.generate(repeatCount, (setIndex) {
          final columnChildren = List.generate(
            widget.itemCount,
            (itemIndex) => widget.itemBuilder(context, itemIndex),
          );

          if (setIndex == 0) {
            return Container(
              key: _firstSetKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: columnChildren,
              ),
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: columnChildren,
          );
        }),
      ),
    );
  }
}
