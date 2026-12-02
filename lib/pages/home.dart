import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import '../hotels/hotel.dart';
import '../hotels/hotel_repository.dart';
import 'add_hotel.dart';
import 'hotel_detail.dart';
import 'owner_hotels.dart';

class Home extends StatefulWidget {
  const Home({super.key, this.authService, this.hotelRepository});

  final AuthService? authService;
  final HotelRepository? hotelRepository;

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  late final AuthService _auth;
  late final Stream<AuthUser?> _userChanges;
  late final HotelRepository _hotels;
  Stream<List<Hotel>>? _hotelChanges;
  late final Stream<AccountRole?> _roleChanges;
  bool _signingOut = false;
  bool _savingRole = false;

  @override
  void initState() {
    super.initState();
    _auth = widget.authService ?? FirebaseAuthService();
    _userChanges = _auth.userChanges;
    _hotels = widget.hotelRepository ?? FirestoreHotelRepository();
    _roleChanges = _hotels.watchRole().distinct().map((role) {
      _hotelChanges = role == AccountRole.guest ? _hotels.watchHotels() : null;
      return role;
    });
  }

  Future<void> _setRole(AccountRole role) async {
    setState(() => _savingRole = true);
    try {
      await _hotels.setRole(role);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo guardar el rol.')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingRole = false);
    }
  }

  Future<void> _signOut() async {
    setState(() => _signingOut = true);
    try {
      await _auth.signOut();
    } on AuthFailure catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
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

  void _openHotelDetail(Hotel hotel) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HotelDetail(hotel: hotel, repository: _hotels),
      ),
    );
  }

  Future<void> _addHotel() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => AddHotel(repository: _hotels)),
    );
    if (!mounted || saved != true) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Hotel guardado.')));
  }

  Widget _accountCard(BuildContext context) {
    return StreamBuilder<AuthUser?>(
      key: const ValueKey('account-card'),
      stream: _userChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }
        if (snapshot.hasError) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('No se pudo cargar tu cuenta.'),
            ),
          );
        }

        final user = snapshot.data;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Te damos la bienvenida, ${user?.displayName?.isNotEmpty == true ? user!.displayName : user?.email ?? 'viajero'}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                const Text('Has iniciado sesión en Booking App.'),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _signingOut ? null : _signOut,
                  child: Text(
                    _signingOut ? 'Cerrando sesión...' : 'Cerrar sesión',
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<AccountRole?>(stream: _roleChanges, builder: _buildHome);

  Widget _buildHome(
    BuildContext context,
    AsyncSnapshot<AccountRole?> snapshot,
  ) {
    final role = snapshot.data;
    final isOwner = role == AccountRole.owner;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              Text(switch (role) {
                AccountRole.guest => 'Encuentra tu estancia',
                AccountRole.owner => 'Mis hoteles',
                null => 'Elige cómo usar Booking App',
              }, style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 8),
              if (role == AccountRole.guest)
                Text(
                  'Descubre un lugar cómodo para tu próximo viaje.',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              const SizedBox(height: 20),
              _accountCard(context),
              const SizedBox(height: 12),
              if (snapshot.hasError)
                const Text('No se pudo cargar tu rol.')
              else if (snapshot.connectionState == ConnectionState.waiting)
                const Center(child: CircularProgressIndicator())
              else if (role == null) ...[
                FilledButton(
                  onPressed: _savingRole
                      ? null
                      : () => _setRole(AccountRole.guest),
                  child: const Text('Continuar como huésped'),
                ),
                OutlinedButton(
                  onPressed: _savingRole
                      ? null
                      : () => _setRole(AccountRole.owner),
                  child: const Text('Continuar como propietario'),
                ),
              ] else
                TextButton(
                  onPressed: _savingRole
                      ? null
                      : () => _setRole(
                          isOwner ? AccountRole.guest : AccountRole.owner,
                        ),
                  child: Text(
                    isOwner ? 'Cambiar a huésped' : 'Cambiar a propietario',
                  ),
                ),
              if (isOwner) ...[
                OutlinedButton(
                  onPressed: _savingRole ? null : _addHotel,
                  child: const Text('Agregar hotel'),
                ),
                OwnerHotels(repository: _hotels),
              ],
              if (role == AccountRole.guest) ...[
                const SizedBox(height: 24),
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Image.asset(
                    'images/home.jpg',
                    width: double.infinity,
                    height: 220,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 24),
                Text('Hoteles', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                StreamBuilder<List<Hotel>>(
                  stream: _hotelChanges,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const Text('No se pudo cargar el catálogo.');
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final hotels = snapshot.data!;
                    if (hotels.isEmpty) {
                      return const Text('Aún no hay hoteles publicados.');
                    }
                    return Column(
                      children: [
                        for (final hotel in hotels)
                          Card(
                            child: ListTile(
                              title: Text(hotel.name),
                              subtitle: Text(hotel.location),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => _openHotelDetail(hotel),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
