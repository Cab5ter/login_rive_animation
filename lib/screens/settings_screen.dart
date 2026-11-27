import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.auth, required this.onLogout});

  final AuthService auth;
  final Future<void> Function() onLogout;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _loggingOut = false;

  @override
  Widget build(BuildContext context) {
    final user = widget.auth.currentUser;
    return Scaffold(
      appBar: AppBar(title: const Text('Configuración')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (user != null)
              _ProfileBadge(user: user)
            else
              const Text('No hay un perfil de Firebase disponible.'),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: _loggingOut
                  ? null
                  : () async {
                      setState(() => _loggingOut = true);
                      await widget.onLogout();
                    },
              icon: const Icon(Icons.logout),
              label: Text(_loggingOut ? 'Cerrando sesión…' : 'Cerrar sesión'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileBadge extends StatelessWidget {
  const _ProfileBadge({required this.user});
  final User user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final photo = user.photoURL;
    final createdAt = user.metadata.creationTime?.toLocal();
    const avatar = Icon(Icons.person_outline, size: 32);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 34,
              child: photo == null || photo.isEmpty
                  ? avatar
                  : ClipOval(
                      child: Image.network(
                        photo,
                        width: 68,
                        height: 68,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => avatar,
                      ),
                    ),
            ),
            const SizedBox(height: 16),
            Text(
              user.displayName ?? 'Perfil de CodeMx',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 24),
            const Text('Correo electrónico'),
            SelectableText(user.email ?? 'Sin correo registrado'),
            const Divider(height: 28),
            const Text('UID de Firebase'),
            SelectableText(user.uid),
            const Divider(height: 28),
            const Text('Fecha de creación'),
            Text(
              createdAt == null
                  ? 'Fecha no disponible'
                  : createdAt.toIso8601String().substring(0, 10),
            ),
          ],
        ),
      ),
    );
  }
}
