import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import '../hotels/hotel_repository.dart';
import '../services/push_notifications.dart';
import '../theme/app_theme.dart';
import '../utils/local_image_picker.dart';
import '../widgets/listing_card.dart';
import '../widgets/push_notifications_tile.dart';

// Pestaña "Perfil": muestra datos del usuario, foto, cambio entre modo huésped/anfitrión y cerrar sesión.
class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    required this.user,
    required this.role,
    required this.repository,
    required this.profilePhotoStream,
    required this.signingOut,
    required this.savingRole,
    required this.onSwitchRole,
    required this.onPublishTap,
    this.onOpenFavorites,
    required this.onSignOut,
  });

  final AuthUser? user;
  final AccountRole role;
  final HotelRepository repository;
  final Stream<String?> profilePhotoStream;
  final bool signingOut;
  final bool savingRole;
  final VoidCallback onSwitchRole;
  final VoidCallback onPublishTap;
  final VoidCallback? onOpenFavorites;
  final VoidCallback onSignOut;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool _uploadingPhoto = false;

  Future<void> _pickAvatar() async {
    if (_uploadingPhoto) return;
    setState(() => _uploadingPhoto = true);
    try {
      final picked = await pickCompressedImages(
        allowMultiple: false,
        maxDimension: 220,
      );
      if (!mounted || picked.isEmpty) return;
      await widget.repository.setProfilePhoto(picked.first);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Foto de perfil actualizada.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo actualizar tu foto de perfil.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final isOwner = widget.role == AccountRole.owner;
    final displayName = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!.trim()
        : (user?.email ?? 'Viajero');
    final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : 'V';

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(22),
        children: [
          const SizedBox(height: 8),
          Text(
            'Perfil',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              StreamBuilder<String?>(
                stream: widget.profilePhotoStream,
                builder: (context, snap) {
                  final bytes = tryDecodeDataImage(snap.data);
                  return GestureDetector(
                    onTap: _pickAvatar,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        CircleAvatar(
                          radius: 36,
                          backgroundColor: AppTheme.brandDark,
                          backgroundImage: bytes != null
                              ? MemoryImage(bytes)
                              : null,
                          child: _uploadingPhoto
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                )
                              : (bytes == null
                                    ? Text(
                                        initial,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 26,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      )
                                    : null),
                        ),
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppTheme.brandWine,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: const Icon(
                              Icons.camera_alt_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Te damos la bienvenida, $displayName',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (user?.email != null)
                      Text(
                        user!.email!,
                        style: const TextStyle(color: AppTheme.neutralGray),
                      ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          isOwner
                              ? 'Modo anfitrión activo'
                              : 'Perfil de viajero',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.brandWine,
                          ),
                        ),
                        const SizedBox(width: 10),
                        InkWell(
                          onTap: _pickAvatar,
                          child: const Text(
                            'Cambiar foto',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              decoration: TextDecoration.underline,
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
          const SizedBox(height: 24),

          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.borderLight),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isOwner
                                ? 'Estás en modo anfitrión'
                                : 'Pon tu espacio en marcha',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isOwner
                                ? 'Administra tus hoteles, casas, precios y reservas o vuelve a explorar estancias como viajero.'
                                : 'Publica tu casa estilo Airbnb o las habitaciones de tu hotel y empieza a recibir huéspedes.',
                            style: const TextStyle(
                              color: AppTheme.neutralGray,
                              fontSize: 13.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.brandWine.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.real_estate_agent_outlined,
                        size: 30,
                        color: AppTheme.brandWine,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.brandDark,
                      ),
                      onPressed: widget.savingRole ? null : widget.onSwitchRole,
                      icon: const Icon(Icons.swap_horiz_rounded, size: 19),
                      label: Text(
                        isOwner
                            ? 'Cambiar a modo viajero'
                            : 'Cambiar a modo anfitrión',
                      ),
                    ),
                    if (!isOwner)
                      OutlinedButton.icon(
                        onPressed: widget.savingRole
                            ? null
                            : widget.onPublishTap,
                        icon: const Icon(Icons.add_home_outlined, size: 19),
                        label: const Text('Publicar alojamiento'),
                      ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),
          const Divider(height: 1),
          if (PushNotifications.supported) ...[
            PushNotificationsTile(enabled: !widget.signingOut),
            const Divider(height: 1),
          ],
          if (widget.onOpenFavorites != null) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.favorite_border_rounded,
                color: AppTheme.brandWine,
              ),
              title: const Text(
                'Mis favoritos guardados',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: widget.onOpenFavorites,
            ),
            const Divider(height: 1),
          ],
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.logout_rounded),
            title: Text(
              widget.signingOut ? 'Cerrando sesión...' : 'Cerrar sesión',
            ),
            onTap: widget.signingOut ? null : widget.onSignOut,
          ),
        ],
      ),
    );
  }
}
