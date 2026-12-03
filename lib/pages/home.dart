import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import '../hotels/hotel.dart';
import '../hotels/hotel_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/listing_card.dart';
import 'add_hotel.dart';
import 'favorites_page.dart';
import 'hotel_detail.dart';
import 'owner_hotels.dart';
import 'profile_page.dart';
import 'travel_ai_page.dart';
import 'trips_page.dart';

// Pantalla principal tras iniciar sesión: alterna entre el modo Huésped (Inicio, Viajes, Perfil)
// y el modo Anfitrión (Anuncios, Reservas, Perfil), con buscador, filtros y destinos dinámicos.
class Home extends StatefulWidget {
  const Home({super.key, this.authService, this.hotelRepository});

  final AuthService? authService;
  final HotelRepository? hotelRepository;

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  late final AuthService _auth;
  late final HotelRepository _hotels;
  late final Stream<AuthUser?> _userChanges;
  late final Stream<AccountRole> _roleChanges;
  late final Stream<List<Hotel>> _exploreHotels;
  late final Stream<Set<String>> _exploreFavorites;
  late final Stream<String?> _ownerProfilePhoto;
  late final Stream<String?> _guestProfilePhoto;
  final TextEditingController _searchController = TextEditingController();

  int _guestTab = 0;
  int _ownerTab = 0;
  bool _signingOut = false;
  bool _savingRole = false;

  String _searchQuery = '';
  PropertyType? _selectedCategory;
  int _minGuests = 1;
  int? _maxPrice;

  static const List<(String city, String subtitle, IconData icon, Color tint)>
  _featuredPlaces = [
    ('Cancún', 'Playas y resorts', Icons.beach_access_rounded, AppTheme.brandBlue),
    ('Valle de Bravo', 'Cabañas y bosque', Icons.cabin_rounded, AppTheme.brandWine),
    ('Oaxaca', 'Hoteles boutique', Icons.villa_rounded, AppTheme.brandRose),
    ('Puebla', 'Centro histórico', Icons.account_balance_rounded, AppTheme.brandBlue),
    ('CDMX', 'Depas y suites', Icons.location_city_rounded, AppTheme.brandRose),
  ];

  static String _normalizeCity(String input) {
    const accents = {
      'á': 'a',
      'é': 'e',
      'í': 'i',
      'ó': 'o',
      'ú': 'u',
      'ü': 'u',
      'ñ': 'n',
    };
    final lower = input.trim().toLowerCase();
    final buffer = StringBuffer();
    for (final rune in lower.runes) {
      final ch = String.fromCharCode(rune);
      buffer.write(accents[ch] ?? ch);
    }
    return buffer.toString();
  }

  List<(String city, String subtitle, IconData icon, Color tint)>
  _destinationsFor(List<Hotel> allHotels) {
    final result = List.of(_featuredPlaces);
    final seen = {for (final p in result) _normalizeCity(p.$1)};
    final counts = <String, int>{};
    final samples = <String, Hotel>{};
    final labels = <String, String>{};

    for (final hotel in allHotels) {
      final raw = hotel.location.split(',').first.trim();
      if (raw.isEmpty) continue;
      final key = _normalizeCity(raw);
      if (seen.contains(key)) continue;
      counts[key] = (counts[key] ?? 0) + 1;
      samples.putIfAbsent(key, () => hotel);
      labels.putIfAbsent(key, () => raw);
    }

    const palette = [
      AppTheme.brandBlue,
      AppTheme.brandWine,
      AppTheme.brandRose,
    ];
    var colorIndex = result.length;
    for (final key in labels.keys) {
      final hotel = samples[key]!;
      final count = counts[key] ?? 1;
      final icon = switch (hotel.propertyType) {
        PropertyType.cabin => Icons.cabin_rounded,
        PropertyType.beachfront => Icons.beach_access_rounded,
        PropertyType.boutiqueHotel => Icons.villa_rounded,
        PropertyType.apartment => Icons.apartment_rounded,
        PropertyType.house => Icons.home_rounded,
        PropertyType.hotel => Icons.hotel_rounded,
      };
      result.add((
        labels[key]!,
        '$count ${count == 1 ? 'alojamiento' : 'alojamientos'}',
        icon,
        palette[colorIndex++ % palette.length],
      ));
    }
    return result;
  }

  @override
  void initState() {
    super.initState();
    _auth = widget.authService ?? FirebaseAuthService();
    _hotels = widget.hotelRepository ?? FirestoreHotelRepository();
    _userChanges = _auth.userChanges;
    _roleChanges = _hotels.watchRole().distinct();
    _exploreHotels = _hotels.watchHotels();
    _exploreFavorites = _hotels.watchFavoriteIds();
    _ownerProfilePhoto = _hotels.watchProfilePhoto();
    _guestProfilePhoto = _hotels.watchProfilePhoto();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _switchRole(AccountRole targetRole) async {
    setState(() => _savingRole = true);
    try {
      await _hotels.setRole(targetRole);
      if (mounted) {
        setState(() {
          _guestTab = 0;
          _ownerTab = 0;
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo cambiar de modo.')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingRole = false);
    }
  }

  Future<void> _publishFromProfile() async {
    await _hotels.setRole(AccountRole.owner);
    if (!mounted) return;
    setState(() => _ownerTab = 0);
    await _addHotel();
  }

  Future<void> _signOut() async {
    setState(() => _signingOut = true);
    try {
      await _auth.signOut();
    } on AuthFailure catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo cerrar sesión. Inténtalo de nuevo.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  Future<void> _toggleFavorite(Hotel hotel) async {
    final id = hotel.id;
    if (id == null) return;
    try {
      await _hotels.toggleFavorite(id);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo actualizar favoritos.')),
        );
      }
    }
  }

  void _openFavoritesScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Mis favoritos')),
          body: FavoritesPage(
            hotelsStream: _hotels.watchHotels(),
            favoritesStream: _hotels.watchFavoriteIds(),
            onOpenHotel: _openHotelDetail,
            onToggleFavorite: _toggleFavorite,
          ),
        ),
      ),
    );
  }

  Future<void> _openHotelDetail(Hotel hotel) async {
    final goToTrips = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => HotelDetail(hotel: hotel, repository: _hotels),
      ),
    );
    if (goToTrips == true && mounted) {
      setState(() => _guestTab = 1);
    }
  }

  void _openTravelAssistant() {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 360),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (_, _, _) => TravelAIPage(repository: _hotels),
        transitionsBuilder: (context, animation, _, child) {
          final progress = animation.drive(
            CurveTween(curve: Curves.easeInOutCubic),
          );
          return FadeTransition(
            opacity: progress,
            child: SlideTransition(
              position: progress.drive(
                Tween(begin: const Offset(0, 0.06), end: Offset.zero),
              ),
              child: child,
            ),
          );
        },
      ),
    );
  }

  Future<void> _addHotel() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => AddHotel(repository: _hotels)),
    );
    if (!mounted || saved != true) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Alojamiento publicado.')));
  }

  Future<void> _openFilterSheet() async {
    var guests = _minGuests;
    var maxPrice = _maxPrice;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 22,
                right: 22,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Filtros de estancia',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Huéspedes',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Capacidad mínima requerida',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.neutralGray,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          IconButton.outlined(
                            onPressed: guests > 1
                                ? () => setModalState(() => guests--)
                                : null,
                            icon: const Icon(Icons.remove, size: 18),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: Text(
                              '$guests',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton.outlined(
                            onPressed: guests < 16
                                ? () => setModalState(() => guests++)
                                : null,
                            icon: const Icon(Icons.add, size: 18),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    maxPrice == null
                        ? 'Precio máximo por noche: Sin límite'
                        : 'Precio máximo: $maxPrice MXN / noche',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Slider(
                    value: (maxPrice ?? 10000).clamp(500, 10000).toDouble(),
                    min: 500,
                    max: 10000,
                    divisions: 19,
                    onChanged: (val) => setModalState(
                      () => maxPrice = val >= 10000 ? null : val.round(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _searchController.clear();
                            _searchQuery = '';
                            _minGuests = 1;
                            _maxPrice = null;
                            _selectedCategory = null;
                          });
                          Navigator.of(ctx).pop();
                        },
                        child: const Text('Limpiar todo'),
                      ),
                      const Spacer(),
                      FilledButton(
                        onPressed: () {
                          setState(() {
                            _minGuests = guests;
                            _maxPrice = maxPrice;
                          });
                          Navigator.of(ctx).pop();
                        },
                        child: const Text('Aplicar'),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  List<Hotel> _applyFilters(List<Hotel> all) {
    final q = _searchQuery.toLowerCase();
    return [
      for (final h in all)
        if ((_selectedCategory == null ||
                h.propertyType == _selectedCategory) &&
            h.maxGuests >= _minGuests &&
            (_maxPrice == null || h.nightlyRate <= _maxPrice!) &&
            (q.isEmpty ||
                h.name.toLowerCase().contains(q) ||
                h.location.toLowerCase().contains(q) ||
                h.description.toLowerCase().contains(q)))
          h,
    ];
  }

  Widget _buildExploreTab(AuthUser? user) {
    final rawName = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!.trim().split(' ').first
        : (user?.email?.split('@').first ?? 'Viajero');
    final hasFilters =
        _searchQuery.isNotEmpty ||
        _selectedCategory != null ||
        _minGuests > 1 ||
        _maxPrice != null;

    return StreamBuilder<Set<String>>(
      stream: _exploreFavorites,
      builder: (context, favSnap) {
        final favIds = favSnap.data ?? const <String>{};
        return StreamBuilder<List<Hotel>>(
          stream: _exploreHotels,
          builder: (context, snapshot) {
            final allHotels = snapshot.data;
            final filtered = allHotels == null
                ? const <Hotel>[]
                : _applyFilters(allHotels);

            return CustomScrollView(
              slivers: [
                // HERO BANNER estilo referencia ("Hey, Name! Tell us where you want to go")
                SliverToBoxAdapter(
                  child: ClipRRect(
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(30),
                      bottomRight: Radius.circular(30),
                    ),
                    child: SizedBox(
                      height: 270,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            'images/home.jpg',
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              color: AppTheme.brandWine,
                            ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0.48),
                                  Colors.black.withValues(alpha: 0.68),
                                ],
                              ),
                            ),
                          ),
                          SafeArea(
                            bottom: false,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                22,
                                14,
                                22,
                                22,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.location_on,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 5),
                                      Expanded(
                                        child: Text(
                                          _searchQuery.isEmpty
                                              ? 'México · Hoteles y Casas'
                                              : _searchQuery,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Asistente de viajes IA',
                                        onPressed: _openTravelAssistant,
                                        style: IconButton.styleFrom(
                                          backgroundColor: Colors.white
                                              .withValues(alpha: 0.22),
                                        ),
                                        icon: const Icon(
                                          Icons.auto_awesome_rounded,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Spacer(),
                                  Text(
                                    '¡Hola, $rawName! Dinos a dónde quieres ir',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                      height: 1.2,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  // Barra buscadora translúcida sobre la foto
                                  Container(
                                    height: 50,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.24,
                                      ),
                                      borderRadius: BorderRadius.circular(28),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.35,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.search_rounded,
                                          color: Colors.white,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: TextField(
                                            controller: _searchController,
                                            onChanged: (v) => setState(
                                              () => _searchQuery = v.trim(),
                                            ),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w500,
                                            ),
                                            cursorColor: Colors.white,
                                            decoration: const InputDecoration(
                                              hintText: 'Buscar destinos, casas o hoteles...',
                                              hintStyle: TextStyle(
                                                color: Colors.white70,
                                              ),
                                              filled: false,
                                              isDense: true,
                                              contentPadding: EdgeInsets.zero,
                                              border: InputBorder.none,
                                              enabledBorder: InputBorder.none,
                                              focusedBorder: InputBorder.none,
                                            ),
                                          ),
                                        ),
                                        if (_searchQuery.isNotEmpty)
                                          IconButton(
                                            visualDensity:
                                                VisualDensity.compact,
                                            onPressed: () => setState(() {
                                              _searchController.clear();
                                              _searchQuery = '';
                                            }),
                                            icon: const Icon(
                                              Icons.clear,
                                              color: Colors.white,
                                              size: 18,
                                            ),
                                          ),
                                        IconButton(
                                          visualDensity: VisualDensity.compact,
                                          tooltip: 'Filtros',
                                          onPressed: _openFilterSheet,
                                          icon: const Icon(
                                            Icons.tune_rounded,
                                            color: Colors.white,
                                            size: 20,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Categorías híbridas: Todos, Casas, Depas, Cabañas, Playa, Hoteles, Boutique
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 62,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      children: [
                        _CategoryChipPill(
                          label: 'Todos',
                          icon: Icons.explore_outlined,
                          selected: _selectedCategory == null,
                          onTap: () => setState(() => _selectedCategory = null),
                        ),
                        for (final type in PropertyType.values)
                          _CategoryChipPill(
                            label: type.shortLabel,
                            icon: type.icon,
                            selected: _selectedCategory == type,
                            onTap: () => setState(
                              () => _selectedCategory =
                                  _selectedCategory == type ? null : type,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                if (snapshot.hasError)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Text('No se pudo cargar el catálogo.'),
                    ),
                  )
                else if (allHotels == null)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (filtered.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.hotel_class_outlined,
                            size: 46,
                            color: AppTheme.neutralGray,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            allHotels.isEmpty
                                ? 'Aún no hay hoteles ni casas publicados.'
                                : 'No encontramos alojamientos con esa búsqueda.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (hasFilters) ...[
                            const SizedBox(height: 14),
                            OutlinedButton(
                              onPressed: () => setState(() {
                                _searchController.clear();
                                _searchQuery = '';
                                _selectedCategory = null;
                                _minGuests = 1;
                                _maxPrice = null;
                              }),
                              child: const Text('Ver todos'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                else ...[
                  // SECCIÓN 1: "Los más relevantes" (Carrusel horizontal de tarjetas grandes como la captura)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20, 16, 20, 12),
                      child: Text(
                        'Los más relevantes',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.brandDark,
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 308,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 18),
                        itemBuilder: (context, index) {
                          final hotel = filtered[index];
                          final isFav =
                              hotel.id != null && favIds.contains(hotel.id);
                          return _FeaturedHorizontalCard(
                            hotel: hotel,
                            isFavorite: isFav,
                            onTap: () => _openHotelDetail(hotel),
                            onToggleFavorite: () => _toggleFavorite(hotel),
                          );
                        },
                      ),
                    ),
                  ),

                  // SECCIÓN 2: "Descubre nuevos destinos"
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20, 26, 20, 12),
                      child: Text(
                        'Descubre nuevos destinos',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.brandDark,
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Builder(
                      builder: (context) {
                        final destinations = _destinationsFor(allHotels);
                        return SizedBox(
                          height: 136,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            itemCount: destinations.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 14),
                            itemBuilder: (context, i) {
                              final place = destinations[i];
                          final foreground = place.$4 == AppTheme.brandWine
                              ? Colors.white
                              : AppTheme.brandDark;
                          return InkWell(
                            onTap: () => setState(() {
                              _searchController.text = place.$1;
                              _searchQuery = place.$1;
                            }),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              width: 155,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                color: place.$4,
                                boxShadow: [
                                  BoxShadow(
                                    color: place.$4.withValues(alpha: 0.24),
                                    blurRadius: 10,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.22,
                                      ),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      place.$3,
                                      color: foreground,
                                      size: 20,
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        place.$1,
                                        style: TextStyle(
                                          color: foreground,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 16,
                                        ),
                                      ),
                                      Text(
                                        place.$2,
                                        style: TextStyle(
                                          color: foreground,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                            },
                          ),
                        );
                      },
                    ),
                  ),

                  // SECCIÓN 3: Catálogo completo estilo Airbnb para seguir bajando
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20, 26, 20, 12),
                      child: Text(
                        'Explora casas y hoteles',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.brandDark,
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                    sliver: SliverList.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 24),
                      itemBuilder: (context, index) {
                        final hotel = filtered[index];
                        final isFav =
                            hotel.id != null && favIds.contains(hotel.id);
                        return ListingCard(
                          hotel: hotel,
                          isFavorite: isFav,
                          onTap: () => _openHotelDetail(hotel),
                          onToggleFavorite: () => _toggleFavorite(hotel),
                        );
                      },
                    ),
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthUser?>(
      stream: _userChanges,
      builder: (context, userSnapshot) {
        final user = userSnapshot.data ?? _auth.currentUser;
        return StreamBuilder<AccountRole>(
          stream: _roleChanges,
          builder: (context, roleSnapshot) {
            final effectiveRole = roleSnapshot.data ?? AccountRole.guest;
            final isOwnerMode = effectiveRole == AccountRole.owner;

            if (isOwnerMode) {
              return Scaffold(
                body: Stack(
                  fit: StackFit.expand,
                  children: [
                    _AnimatedTabPage(
                      active: _ownerTab == 0,
                      child: OwnerHotels(
                        repository: _hotels,
                        onAddHotel: _addHotel,
                      ),
                    ),
                    _AnimatedTabPage(
                      active: _ownerTab == 1,
                      child: OwnerAllBookingsPage(repository: _hotels),
                    ),
                    _AnimatedTabPage(
                      active: _ownerTab == 2,
                      child: ProfilePage(
                        user: user,
                        role: effectiveRole,
                        repository: _hotels,
                        profilePhotoStream: _ownerProfilePhoto,
                        signingOut: _signingOut,
                        savingRole: _savingRole,
                        onSwitchRole: () => _switchRole(AccountRole.guest),
                        onPublishTap: _addHotel,
                        onSignOut: _signOut,
                      ),
                    ),
                  ],
                ),
                bottomNavigationBar: _DarkCurvedNavBar(
                  selectedIndex: _ownerTab,
                  onTap: (idx) => setState(() => _ownerTab = idx),
                  items: const [
                    (Icons.maps_home_work_rounded, 'Anuncios'),
                    (Icons.event_note_rounded, 'Reservas'),
                    (Icons.person_rounded, 'Perfil'),
                  ],
                ),
              );
            }

            return Scaffold(
              backgroundColor: AppTheme.surfaceSoft,
              body: Stack(
                fit: StackFit.expand,
                children: [
                  _AnimatedTabPage(
                    active: _guestTab == 0,
                    child: _buildExploreTab(user),
                  ),
                  _AnimatedTabPage(
                    active: _guestTab == 1,
                    child: TripsPage(
                      repository: _hotels,
                      onExploreTap: () => setState(() => _guestTab = 0),
                    ),
                  ),
                  _AnimatedTabPage(
                    active: _guestTab == 2,
                    child: ProfilePage(
                      user: user,
                      role: effectiveRole,
                      repository: _hotels,
                      profilePhotoStream: _guestProfilePhoto,
                      signingOut: _signingOut,
                      savingRole: _savingRole,
                      onSwitchRole: () => _switchRole(AccountRole.owner),
                      onPublishTap: _publishFromProfile,
                      onOpenFavorites: _openFavoritesScreen,
                      onSignOut: _signOut,
                    ),
                  ),
                ],
              ),
              bottomNavigationBar: _DarkCurvedNavBar(
                selectedIndex: _guestTab,
                onTap: (idx) => setState(() => _guestTab = idx),
                items: const [
                  (Icons.home_rounded, 'Inicio'),
                  (Icons.shopping_bag_rounded, 'Viajes'),
                  (Icons.person_rounded, 'Perfil'),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _FeaturedHorizontalCard extends StatelessWidget {
  const _FeaturedHorizontalCard({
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
  Widget build(BuildContext context) {
    final firstPhoto = hotel.imageUrls.isNotEmpty
        ? hotel.imageUrls.first
        : null;

    return Material(
      color: Colors.white,
      elevation: 3,
      shadowColor: Colors.black.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: SizedBox(
          width: 278,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  PropertyPhoto(
                    imageUrl: firstPhoto,
                    propertyType: hotel.propertyType,
                    width: 278,
                    height: 192,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(22),
                      bottom: Radius.circular(18),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        hotel.propertyType.label,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: IconButton(
                      onPressed: onToggleFavorite,
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black.withValues(alpha: 0.30),
                      ),
                      icon: Icon(
                        isFavorite ? Icons.favorite : Icons.favorite_border,
                        color: isFavorite ? AppTheme.brandRose : Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            hotel.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.brandDark,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '\$${hotel.nightlyRate}',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.brandDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on,
                          size: 17,
                          color: AppTheme.brandWine,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            hotel.location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: AppTheme.neutralGray,
                              fontWeight: FontWeight.w500,
                            ),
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
    );
  }
}

class _CategoryChipPill extends StatelessWidget {
  const _CategoryChipPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppTheme.brandWine : Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: selected
                  ? AppTheme.brandWine
                  : AppTheme.borderLight,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 17,
                color: selected ? Colors.white : AppTheme.neutralGray,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : AppTheme.brandDark,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnimatedTabPage extends StatelessWidget {
  const _AnimatedTabPage({required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ExcludeFocus(
      excluding: !active,
      child: ExcludeSemantics(
        excluding: !active,
        child: IgnorePointer(
          ignoring: !active,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeInOutCubic,
            opacity: active ? 1 : 0,
            child: AnimatedSlide(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeInOutCubic,
              offset: active ? Offset.zero : const Offset(0, 0.025),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _DarkCurvedNavBar extends StatelessWidget {
  const _DarkCurvedNavBar({
    required this.selectedIndex,
    required this.onTap,
    required this.items,
  });

  final int selectedIndex;
  final ValueChanged<int> onTap;
  final List<(IconData icon, String label)> items;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: LayoutBuilder(
            builder: (context, constraints) {
              const horizontalPad = 8.0;
              const circleSize = 48.0;
              final count = items.length;
              final innerWidth = constraints.maxWidth - horizontalPad * 2;
              final itemWidth = innerWidth / count;
              final circleLeft =
                  horizontalPad +
                  selectedIndex * itemWidth +
                  (itemWidth - circleSize) / 2;

              return SizedBox(
                height: 74,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.bottomCenter,
                  children: [
                    // Barra oscura flotante
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 60,
                      child: Material(
                        color: AppTheme.brandDark,
                        elevation: 8,
                        shadowColor: Colors.black.withValues(alpha: 0.28),
                        borderRadius: BorderRadius.circular(26),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: horizontalPad,
                          ),
                          child: Row(
                            children: [
                              for (var i = 0; i < count; i++)
                                Expanded(child: _destination(i)),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Círculo rosado elevado que se desliza a la sección seleccionada
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 380),
                      curve: Curves.easeInOutCubic,
                      left: circleLeft,
                      top: 0,
                      width: circleSize,
                      height: circleSize,
                      child: IgnorePointer(
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppTheme.brandRose,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppTheme.brandDark,
                              width: 2.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.brandRose.withValues(
                                  alpha: 0.35,
                                ),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Center(
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 280),
                              switchInCurve: Curves.easeInOut,
                              switchOutCurve: Curves.easeInOut,
                              child: Icon(
                                items[selectedIndex].$1,
                                key: ValueKey<int>(selectedIndex),
                                color: AppTheme.brandWine,
                                size: 23,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _destination(int index) {
    final (icon, label) = items[index];
    final selected = selectedIndex == index;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: () => onTap(index),
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: 60,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Cuando está seleccionada, el ícono sube al círculo rosado animado
              AnimatedOpacity(
                duration: const Duration(milliseconds: 160),
                opacity: selected ? 0 : 1,
                child: Icon(icon, color: Colors.white70, size: 20),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeInOutCubic,
                height: selected ? 8 : 3,
              ),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 220),
                style: TextStyle(
                  color: selected ? AppTheme.brandRose : Colors.white70,
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
