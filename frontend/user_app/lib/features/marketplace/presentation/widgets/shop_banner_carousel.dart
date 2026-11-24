import 'dart:async';

import 'package:flutter/material.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

import '../../../../core/ui/app_spacing.dart';
import '../../domain/marketplace_shop_banner.dart';

class ShopBannerCarousel extends StatefulWidget {
  const ShopBannerCarousel({
    super.key,
    required this.banners,
    required this.onShopDealsPressed,
    this.liveDealCount = 0,
  });

  final List<MarketplaceShopBanner> banners;
  final VoidCallback onShopDealsPressed;
  final int liveDealCount;

  @override
  State<ShopBannerCarousel> createState() => _ShopBannerCarouselState();
}

class _ShopBannerCarouselState extends State<ShopBannerCarousel> {
  final PageController _controller = PageController(viewportFraction: 0.91);
  Timer? _autoSlideTimer;
  int _activeIndex = 0;
  bool _userTouching = false;

  @override
  void initState() {
    super.initState();
    _startAutoSlide();
  }

  @override
  void didUpdateWidget(covariant ShopBannerCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.banners.isNotEmpty && _activeIndex >= widget.banners.length) {
      _activeIndex = 0;
      if (_controller.hasClients) {
        _controller.jumpToPage(0);
      }
    }
  }

  void _startAutoSlide() {
    _autoSlideTimer?.cancel();
    _autoSlideTimer = Timer.periodic(const Duration(milliseconds: 4500), (_) {
      if (!mounted ||
          _userTouching ||
          !_controller.hasClients ||
          widget.banners.length <= 1) {
        return;
      }
      final next = (_activeIndex + 1) % widget.banners.length;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _autoSlideTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  String _liveDealsMetaText() {
    if (widget.liveDealCount <= 0) {
      return 'Tap to browse rescue deals';
    }
    return widget.liveDealCount == 1
        ? '1 rescue deal live nearby'
        : '${widget.liveDealCount} rescue deals live nearby';
  }

  @override
  Widget build(BuildContext context) {
    final banners = widget.banners;
    if (banners.isEmpty) return const SizedBox.shrink();

    final horizontalPad = pagePadding(context).left;
    final hasMultiple = banners.length > 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(horizontalPad, 0, horizontalPad, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Featured Deals',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                        letterSpacing: -0.2,
                      ),
                    ),
                    SizedBox(height: 1),
                    Text(
                      'Curated promotions from Surplify',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0xFFBBF7D0)),
                ),
                child: Text(
                  hasMultiple ? '${banners.length} Active' : 'Live Promo',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF166534),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (!hasMultiple)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPad),
            child: _EditorialDealHeroCard(
              banner: banners.first,
              slideIndex: 0,
              totalSlides: 1,
              metaText: _liveDealsMetaText(),
              onTap: widget.onShopDealsPressed,
            ),
          )
        else ...[
          SizedBox(
            height: 192,
            child: Listener(
              onPointerDown: (_) => _userTouching = true,
              onPointerUp: (_) => _userTouching = false,
              onPointerCancel: (_) => _userTouching = false,
              child: PageView.builder(
                controller: _controller,
                itemCount: banners.length,
                onPageChanged: (index) {
                  setState(() => _activeIndex = index);
                },
                itemBuilder: (context, index) {
                  final isActive = index == _activeIndex;
                  return AnimatedPadding(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    padding: EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: isActive ? 0 : 6,
                    ),
                    child: _EditorialDealHeroCard(
                      banner: banners[index],
                      slideIndex: index,
                      totalSlides: banners.length,
                      metaText: _liveDealsMetaText(),
                      onTap: widget.onShopDealsPressed,
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: SmoothPageIndicator(
              controller: _controller,
              count: banners.length,
              effect: const ExpandingDotsEffect(
                dotHeight: 6,
                dotWidth: 6,
                expansionFactor: 3.4,
                spacing: 6,
                activeDotColor: Color(0xFF1F7A4D),
                dotColor: Color(0xFFCBD5E1),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _EditorialDealHeroCard extends StatelessWidget {
  const _EditorialDealHeroCard({
    required this.banner,
    required this.slideIndex,
    required this.totalSlides,
    required this.metaText,
    required this.onTap,
  });

  final MarketplaceShopBanner banner;
  final int slideIndex;
  final int totalSlides;
  final String metaText;
  final VoidCallback onTap;

  static const List<List<Color>> _fallbackGradients = [
    [Color(0xFF14532D), Color(0xFF1F7A4D), Color(0xFF0F766E)],
    [Color(0xFF065F46), Color(0xFF047857), Color(0xFF15803D)],
    [Color(0xFF1E3A5F), Color(0xFF1F7A4D), Color(0xFF166534)],
  ];

  @override
  Widget build(BuildContext context) {
    final gradientColors =
        _fallbackGradients[slideIndex % _fallbackGradients.length];
    final hasImage = banner.imageUrl.trim().isNotEmpty;
    final hasSubtitle = banner.subtitle.trim().isNotEmpty;
    final displayTitle = banner.title.trim().isNotEmpty
        ? banner.title.trim()
        : 'Surplify Featured Deal';

    return Container(
      height: 188,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x260F172A),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Material(
          color: const Color(0xFF14532D),
          child: InkWell(
            onTap: onTap,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Base botanical fallback gradient (visible while loading or when no image)
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: gradientColors,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                ),

                // Crisp full-bleed Admin artwork
                if (hasImage)
                  Image.network(
                    banner.imageUrl,
                    fit: BoxFit.cover,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return const Center(
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white70,
                          ),
                        ),
                      );
                    },
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),

                // Editorial bottom-up vignette: keeps top artwork bright & crisp
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x260F172A),
                        Color(0x0D0F172A),
                        Color(0xBD0F172A),
                        Color(0xEE0F172A),
                      ],
                      stops: [0.0, 0.36, 0.72, 1.0],
                    ),
                  ),
                ),

                // Foreground content
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Top floating badge row
                      Row(
                        children: [
                          _DealStatusPill(isNew: banner.isNew),
                          const Spacer(),
                          if (totalSlides > 1)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0x990F172A),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: const Color(0x38FFFFFF),
                                ),
                              ),
                              child: Text(
                                '${slideIndex + 1} / $totalSlides',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const Spacer(),

                      // Full-width headline & subtitle
                      Text(
                        displayTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          height: 1.15,
                          shadows: [
                            Shadow(
                              color: Color(0x59000000),
                              blurRadius: 6,
                              offset: Offset(0, 1),
                            ),
                          ],
                        ),
                      ),
                      if (hasSubtitle) ...[
                        const SizedBox(height: 3),
                        Text(
                          banner.subtitle.trim(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xE6F1F5F9),
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            height: 1.32,
                          ),
                        ),
                      ],
                      const SizedBox(height: 9),

                      // Compact integrated bottom CTA bar
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              metaText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFA7F3D0),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(999),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x33000000),
                                  blurRadius: 8,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Explore Deals',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                SizedBox(width: 4),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 13,
                                  color: Color(0xFF1F7A4D),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DealStatusPill extends StatelessWidget {
  const _DealStatusPill({required this.isNew});

  final bool isNew;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: isNew ? const Color(0xEB1F7A4D) : const Color(0x990F172A),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isNew ? const Color(0x9986EFAC) : const Color(0x38FFFFFF),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isNew) ...[
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: Color(0xFF86EFAC),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            isNew ? 'NEW DEAL' : 'FEATURED',
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
