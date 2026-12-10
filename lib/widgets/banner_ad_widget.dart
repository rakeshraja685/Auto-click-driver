import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';

/// Small anchored banner at the top of the Home shell.
///
/// It reserves no space while loading or when no fill is available, so it
/// never pushes the driver UI around. Uses Google's public test unit until a
/// real AdMob banner unit ID is supplied.
class BannerAdWidget extends StatefulWidget {
  const BannerAdWidget({super.key});

  static const String androidTestUnitId =
      'ca-app-pub-3940256099942544/6300978111';

  @override
  State<BannerAdWidget> createState() => _BannerAdWidgetState();
}

class _BannerAdWidgetState extends State<BannerAdWidget> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ad = BannerAd(
      adUnitId: BannerAdWidget.androidTestUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (failed, _) {
          _safeDispose(failed);
          if (mounted) setState(() => _ad = null);
        },
      ),
    );
    _ad = ad;
    try {
      await ad.load();
    } catch (_) {
      // No ads plugin (widget tests) or no network: stay silently collapsed.
      _safeDispose(ad);
      if (mounted) setState(() => _ad = null);
    }
  }

  void _safeDispose(Ad ad) {
    try {
      ad.dispose();
    } catch (_) {
      // Already disposed or no native plugin.
    }
  }

  @override
  void dispose() {
    final ad = _ad;
    if (ad != null) _safeDispose(ad);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (!_loaded || ad == null) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: SizedBox(
        width: ad.size.width.toDouble(),
        height: ad.size.height.toDouble(),
        child: AdWidget(ad: ad),
      ),
    );
  }
}
