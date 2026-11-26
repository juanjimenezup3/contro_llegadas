import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/utils/date_time_formatter.dart';
import '../../../domain/entities/copia_seguridad_info.dart';
import '../../../domain/services/save_dialog_service.dart';
import '../../../domain/use_cases/gestionar_copias_seguridad_use_case.dart';
import '../../../domain/use_cases/verificar_base_datos_use_case.dart';
import '../../widgets/database_status_card.dart';

/// Pantalla de estado local y copias de seguridad de la base de datos SQLite.
class SistemaPage extends StatefulWidget {
  const SistemaPage({
    super.key,
    required this.verificarBaseDatosUseCase,
    required this.gestionarCopiasSeguridadUseCase,
    required this.saveDialogService,
  });

  final VerificarBaseDatosUseCase verificarBaseDatosUseCase;
  final GestionarCopiasSeguridadUseCase gestionarCopiasSeguridadUseCase;
  final SaveDialogService saveDialogService;

  @override
  State<SistemaPage> createState() => _SistemaPageState();
}

class _SistemaPageState extends State<SistemaPage> {
  bool _cargando = true;
  bool _respaldando = false;
  EstadoBaseDatos? _estadoBaseDatos;
  List<CopiaSeguridadInfo> _copias = const [];
  String? _carpetaRespaldos;

  @override
  void initState() {
    super.initState();
    _cargarTodo();
  }

  Future<void> _cargarTodo() async {
    final estado = await widget.verificarBaseDatosUseCase();
    final carpeta =
        await widget.saveDialogService.obtenerCarpetaRespaldosPorDefecto();
    final copias =
        await widget.gestionarCopiasSeguridadUseCase.listarCopiasLocales();
    if (!mounted) return;
    setState(() {
      _estadoBaseDatos = estado;
      _carpetaRespaldos = carpeta;
      _copias = copias;
      _cargando = false;
    });
  }

  Future<void> _crearCopiaRapida() async {
    if (_respaldando) return;
    setState(() => _respaldando = true);

    try {
      final copia =
          await widget.gestionarCopiasSeguridadUseCase.crearCopiaRapida();
      await _cargarTodo();
      if (!mounted) return;
      _notificarExito(copia);
    } catch (error) {
      if (!mounted) return;
      _notificarError(error.toString());
    } finally {
      if (mounted) {
        setState(() => _respaldando = false);
      }
    }
  }

  Future<void> _guardarCopiaEn() async {
    if (_respaldando) return;
    setState(() => _respaldando = true);

    try {
      final ruta =
          await widget.saveDialogService.seleccionarRutaGuardarRespaldo(
        defaultFileName:
            widget.gestionarCopiasSeguridadUseCase.generarNombreRespaldo(),
      );
      if (ruta == null || ruta.trim().isEmpty) {
        return;
      }

      final copia =
          await widget.gestionarCopiasSeguridadUseCase.crearCopiaEnRuta(ruta);
      await _cargarTodo();
      if (!mounted) return;
      _notificarExito(copia);
    } catch (error) {
      if (!mounted) return;
      _notificarError(error.toString());
    } finally {
      if (mounted) {
        setState(() => _respaldando = false);
      }
    }
  }

  void _abrirCarpetaRespaldos() {
    final carpeta = _carpetaRespaldos;
    if (carpeta == null || !Platform.isWindows) return;
    Process.run('explorer.exe', [carpeta]);
  }

  void _notificarExito(CopiaSeguridadInfo copia) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 6),
        content: Text('Copia de seguridad guardada: ${copia.rutaArchivo}'),
        action: SnackBarAction(
          label: 'Abrir carpeta',
          onPressed: () {
            if (Platform.isWindows) {
              Process.run('explorer.exe', ['/select,${copia.rutaArchivo}']);
            }
          },
        ),
      ),
    );
  }

  void _notificarError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFFB91C1C),
        content: Text('No se pudo crear la copia de seguridad: $message'),
      ),
    );
  }

  String _formatSize(int bytes) {
    final kb = (bytes / 1024).ceil();
    return '$kb KB';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Sistema y copias de seguridad',
                style: textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 16),
              DatabaseStatusCard(
                cargando: _cargando,
                estado: _estadoBaseDatos,
              ),
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Copias de seguridad locales',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (_carpetaRespaldos != null)
                        Text(
                          'Carpeta predeterminada: $_carpetaRespaldos',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          FilledButton.icon(
                            key: const Key('sistema_quick_backup_button'),
                            onPressed: _respaldando ? null : _crearCopiaRapida,
                            icon: const Icon(Icons.backup_outlined),
                            label: Text(
                              _respaldando
                                  ? 'Creando copia...'
                                  : 'Crear copia rápida',
                            ),
                          ),
                          OutlinedButton.icon(
                            key: const Key('sistema_save_backup_button'),
                            onPressed: _respaldando ? null : _guardarCopiaEn,
                            icon: const Icon(Icons.save_as_outlined),
                            label: const Text('Guardar copia en...'),
                          ),
                          TextButton.icon(
                            onPressed: _carpetaRespaldos == null
                                ? null
                                : _abrirCarpetaRespaldos,
                            icon: const Icon(Icons.folder_open_outlined),
                            label: const Text('Abrir carpeta'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Copias locales guardadas (${_copias.length})',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 12),
              if (_copias.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: Text(
                        'Aún no se han generado copias de seguridad en la carpeta local.',
                        style: TextStyle(color: Color(0xFF64748B)),
                      ),
                    ),
                  ),
                )
              else
                Card(
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _copias.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, color: Color(0xFFE2E8F0)),
                    itemBuilder: (context, index) {
                      final copia = _copias[index];
                      final fecha = DateTimeFormatter.formatDateFriendly(
                        DateTimeFormatter.formatDate(copia.fechaModificacion),
                      );
                      final hora = DateTimeFormatter.formatTime12h(
                        DateTimeFormatter.formatTime(copia.fechaModificacion),
                      );
                      return ListTile(
                        leading: const Icon(
                          Icons.storage_outlined,
                          color: Color(0xFF1E3A5F),
                        ),
                        title: Text(
                          copia.nombreArchivo,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text('$fecha • $hora'),
                        trailing: Text(
                          _formatSize(copia.tamanoBytes),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF475569),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
