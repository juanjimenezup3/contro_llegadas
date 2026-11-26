import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../domain/services/camera_config_service.dart';
import '../../../domain/services/save_dialog_service.dart';
import '../../../domain/use_cases/escanear_cedula_use_case.dart';
import '../../../domain/use_cases/exportar_reporte_excel_use_case.dart';
import '../../../domain/use_cases/gestionar_copias_seguridad_use_case.dart';
import '../../../domain/use_cases/gestionar_empleados_use_case.dart';
import '../../../domain/use_cases/gestionar_llegadas_use_case.dart';
import '../../../domain/use_cases/obtener_llegadas_use_case.dart';
import '../../../domain/use_cases/registrar_llegada_use_case.dart';
import '../../../domain/use_cases/verificar_base_datos_use_case.dart';
import '../empleados/empleados_page.dart';
import '../historial/historial_page.dart';
import '../registro/registro_page.dart';
import '../sistema/sistema_page.dart';

/// Ventana principal de escritorio con navegación entre Registro, Empleados, Historial y Sistema.
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.verificarBaseDatosUseCase,
    required this.registrarLlegadaUseCase,
    required this.obtenerLlegadasUseCase,
    required this.gestionarLlegadasUseCase,
    required this.gestionarEmpleadosUseCase,
    required this.escanearCedulaUseCase,
    required this.exportarReporteExcelUseCase,
    required this.gestionarCopiasSeguridadUseCase,
    required this.saveDialogService,
    required this.cameraConfigService,
  });

  final VerificarBaseDatosUseCase verificarBaseDatosUseCase;
  final RegistrarLlegadaUseCase registrarLlegadaUseCase;
  final ObtenerLlegadasUseCase obtenerLlegadasUseCase;
  final GestionarLlegadasUseCase gestionarLlegadasUseCase;
  final GestionarEmpleadosUseCase gestionarEmpleadosUseCase;
  final EscanearCedulaUseCase escanearCedulaUseCase;
  final ExportarReporteExcelUseCase exportarReporteExcelUseCase;
  final GestionarCopiasSeguridadUseCase gestionarCopiasSeguridadUseCase;
  final SaveDialogService saveDialogService;
  final CameraConfigService cameraConfigService;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _selectedIndex = 0;
  bool _cargandoEstado = true;
  EstadoBaseDatos? _estadoBaseDatos;

  @override
  void initState() {
    super.initState();
    _verificarBaseDatos();
  }

  Future<void> _verificarBaseDatos() async {
    final resultado = await widget.verificarBaseDatosUseCase();
    if (!mounted) return;
    setState(() {
      _estadoBaseDatos = resultado;
      _cargandoEstado = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final body = switch (_selectedIndex) {
      0 => RegistroPage(
        registrarLlegadaUseCase: widget.registrarLlegadaUseCase,
        obtenerLlegadasUseCase: widget.obtenerLlegadasUseCase,
        gestionarLlegadasUseCase: widget.gestionarLlegadasUseCase,
        escanearCedulaUseCase: widget.escanearCedulaUseCase,
        exportarReporteExcelUseCase: widget.exportarReporteExcelUseCase,
        saveDialogService: widget.saveDialogService,
        cameraConfigService: widget.cameraConfigService,
      ),
      1 => EmpleadosPage(
        gestionarEmpleadosUseCase: widget.gestionarEmpleadosUseCase,
        onEmpleadosActualizados: _verificarBaseDatos,
      ),
      2 => HistorialPage(
        obtenerLlegadasUseCase: widget.obtenerLlegadasUseCase,
        gestionarLlegadasUseCase: widget.gestionarLlegadasUseCase,
        exportarReporteExcelUseCase: widget.exportarReporteExcelUseCase,
        saveDialogService: widget.saveDialogService,
      ),
      _ => SistemaPage(
        verificarBaseDatosUseCase: widget.verificarBaseDatosUseCase,
        gestionarCopiasSeguridadUseCase: widget.gestionarCopiasSeguridadUseCase,
        saveDialogService: widget.saveDialogService,
      ),
    };

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 1080;

          return Row(
            children: [
              NavigationRail(
                extended: isWide,
                minWidth: 68,
                minExtendedWidth: 210,
                labelType: isWide
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.all,
                backgroundColor: Colors.white,
                selectedIndex: _selectedIndex,
                onDestinationSelected: (index) {
                  setState(() => _selectedIndex = index);
                },
                leading: isWide
                    ? const Padding(
                        padding: EdgeInsets.fromLTRB(16, 20, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppConstants.appTitleUpper,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Uso local',
                              style: TextStyle(
                                fontSize: 12,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      )
                    : const Padding(
                        padding: EdgeInsets.symmetric(vertical: 14),
                        child: Icon(
                          Icons.qr_code_scanner,
                          color: Color(0xFF1E3A5F),
                        ),
                      ),
                destinations: const [
                  NavigationRailDestination(
                    icon: Icon(Icons.how_to_reg_outlined),
                    selectedIcon: Icon(Icons.how_to_reg),
                    label: Text('Registro'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.people_outline),
                    selectedIcon: Icon(Icons.people),
                    label: Text('Empleados'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.history_outlined),
                    selectedIcon: Icon(Icons.history),
                    label: Text('Historial'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.settings_outlined),
                    selectedIcon: Icon(Icons.settings),
                    label: Text('Sistema'),
                  ),
                ],
                trailing: Expanded(
                  child: Align(
                    alignment: isWide
                        ? Alignment.bottomLeft
                        : Alignment.bottomCenter,
                    child: Padding(
                      padding: EdgeInsets.all(isWide ? 14 : 8),
                      child: InkWell(
                        onTap: () => setState(() => _selectedIndex = 3),
                        borderRadius: BorderRadius.circular(10),
                        child: isWide
                            ? Container(
                                width: 182,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: _buildSidebarStatus(),
                              )
                            : _buildCompactSidebarStatus(),
                      ),
                    ),
                  ),
                ),
              ),
              const VerticalDivider(width: 1, color: Color(0xFFE2E8F0)),
              Expanded(child: body),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSidebarStatus() {
    if (_cargandoEstado) {
      return const Text(
        'Verificando BD local...',
        style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
      );
    }

    final estado = _estadoBaseDatos;
    if (estado != null && estado.listaParaUsar) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Base de datos local:',
            style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 2),
          const Text(
            '✓ Conectada',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(0xFF15803D),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${estado.totalEmpleados} empleados',
            style: const TextStyle(fontSize: 12, color: Color(0xFF334155)),
          ),
        ],
      );
    }

    return const Text(
      'BD local: Error',
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: Color(0xFFB91C1C),
      ),
    );
  }

  Widget _buildCompactSidebarStatus() {
    final conectado =
        !_cargandoEstado && (_estadoBaseDatos?.listaParaUsar ?? false);
    final tooltip = _cargandoEstado
        ? 'Verificando BD local...'
        : conectado
            ? 'BD local conectada (${_estadoBaseDatos!.totalEmpleados} empleados)'
            : 'BD local: Error';
    return Tooltip(
      message: tooltip,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: conectado ? const Color(0xFFF0FDF4) : const Color(0xFFFEF2F2),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color:
                conectado ? const Color(0xFFBBF7D0) : const Color(0xFFFECACA),
          ),
        ),
        child: Icon(
          conectado ? Icons.check_circle_outline : Icons.error_outline,
          size: 20,
          color: conectado ? const Color(0xFF15803D) : const Color(0xFFB91C1C),
        ),
      ),
    );
  }
}
