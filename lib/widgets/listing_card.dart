import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../hotels/hotel.dart';
import '../theme/app_theme.dart';

Uint8List? tryDecodeDataImage(String? value) {
  if (value == null || !value.startsWith('data:image/')) return null;
  final comma = value.indexOf(',');
  if (comma < 0 || comma + 1 >= value.length) return null;
  try {
    return base64Decode(value.substring(comma + 1));
  } catch (_) {
    return null;
  }
}

// Widget para mostrar la foto principal de un alojamiento (soporta URL de red, base64 o respaldo).
class PropertyPhoto extends StatelessWidget {
  const PropertyPhoto({
    super.key,
    this.imageUrl,
    this.propertyType = PropertyType.hotel,
    this.height,
    this.width,
    this.borderRadius = BorderRadius.zero,
  });

  final String? imageUrl;
  final PropertyType propertyType;
  final double? height;
  final double? width;
  final BorderRadius borderRadius;

  Widget _fallback() {
    return Image.asset(
      'images/home.jpg',
      width: width,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppTheme.brandBlue.withValues(alpha: 0.55),
              AppTheme.surfaceSoft,
            ],
          ),
        ),
        child: Center(
          child: Icon(
            propertyType.icon,
            size: 44,
            color: AppTheme.brandDark.withValues(alpha: 0.55),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim() ?? '';
    final memBytes = tryDecodeDataImage(url);
    Widget child;
    if (memBytes != null) {
      child = Image.memory(
        memBytes,
        width: width,
        height: height,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _fallback(),
      );
    } else if (url.isEmpty) {
      child = _fallback();
    } else if (url.startsWith('http://') || url.startsWith('https://')) {
      child = Image.network(
        url,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _fallback(),
      );
    } else {
      child = Image.asset(
        url,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _fallback(),
      );
    }

    if (borderRadius == BorderRadius.zero) return child;
    return ClipRRect(borderRadius: borderRadius, child: child);
  }
}

// Tarjeta reutilizable de alojamiento con foto, precio por noche, calificación y botón de favorito.
class ListingCard extends StatefulWidget {
  const ListingCard({
    super.key,
    required this.hotel,
    required this.isFavorite,
    required this.onTap,
    required this.onToggleFavorite,
  });

  final Hotel hotel;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  @override
  State<ListingCard> createState() => _ListingCardState();
}

class _ListingCardState extends State<ListingCard> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final hotel = widget.hotel;
    final photos = hotel.imageUrls.isEmpty
        ? const <String?>[null]
        : hotel.imageUrls;

    final badgeText = hotel.propertyType.isHotelType
        ? '${hotel.propertyType.label} · ${hotel.unitsAvailable} hab.'
        : hotel.propertyType.label;

    return InkWell(
      onTap: widget.onTap,
      borderRadius: BorderRadius.circular(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: SizedBox(
                  height: 235,
                  width: double.infinity,
                  child: photos.length == 1
                      ? PropertyPhoto(
                          imageUrl: photos.first,
                          propertyType: hotel.propertyType,
                          height: 235,
                          width: double.infinity,
                        )
                      : PageView.builder(
                          itemCount: photos.length,
                          onPageChanged: (idx) => setState(() => _page = idx),
                          itemBuilder: (_, idx) => PropertyPhoto(
                            imageUrl: photos[idx],
                            propertyType: hotel.propertyType,
                            height: 235,
                            width: double.infinity,
                          ),
                        ),
                ),
              ),
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.93),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        hotel.propertyType.icon,
                        size: 15,
                        color: AppTheme.brandDark,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        badgeText,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.brandDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: IconButton(
                  tooltip: widget.isFavorite
                      ? 'Quitar de favoritos'
                      : 'Guardar en favoritos',
                  onPressed: widget.onToggleFavorite,
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black.withValues(alpha: 0.32),
                  ),
                  icon: Icon(
                    widget.isFavorite ? Icons.favorite : Icons.favorite_border,
                    color: widget.isFavorite
                        ? AppTheme.brandRose
                        : Colors.white,
                    size: 22,
                  ),
                ),
              ),
              if (photos.length > 1)
                Positioned(
                  bottom: 10,
                  left: 0,
                  right: 0,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < photos.length; i++)
                        Container(
                          width: i == _page ? 7 : 5.5,
                          height: i == _page ? 7 : 5.5,
                          margin: const EdgeInsets.symmetric(horizontal: 2.5),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i == _page
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.6),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 11),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  hotel.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.brandDark,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.star_rounded, size: 17, color: AppTheme.brandDark),
                  const SizedBox(width: 2),
                  Text(
                    hotel.rating.toStringAsFixed(2),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.brandDark,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            hotel.location,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              color: AppTheme.neutralGray,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            hotel.capacitySummary,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13.5,
              color: AppTheme.neutralGray,
            ),
          ),
          const SizedBox(height: 6),
          RichText(
            text: TextSpan(
              style: const TextStyle(fontSize: 15, color: AppTheme.brandDark),
              children: [
                TextSpan(
                  text: '${hotel.nightlyRate} MXN',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const TextSpan(
                  text: ' por noche',
                  style: TextStyle(color: AppTheme.neutralGray),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
