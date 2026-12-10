import 'package:flutter/material.dart';
import '../service/api_result.dart';
import '../service/api_service.dart';
import '../service/session_wrapper.dart';
import '../theme/app_semantic_colors.dart';
import '../theme/app_spacing.dart';
import '../ui/date_format.dart';
import '../ui/evidence.dart';
import '../ui/ui.dart';
import '../widgets/common_widgets.dart';

JustificanteEstado _estadoDe(String e) => switch (e.toLowerCase()) {
      'aprobado' => JustificanteEstado.aprobado,
      'rechazado' => JustificanteEstado.rechazado,
      _ => JustificanteEstado.pendiente,
    };

/// Bandeja de revisión de justificantes del Tutor. Filtro por defecto:
/// "Pendientes". Aprobar/Rechazar solo en pendientes; el rechazo exige motivo.
class JustificantesTutorScreen extends StatefulWidget {
  /// true: se muestra dentro de un RoleShell (sin AppBar ni SessionWrapper propios).
  final bool embedded;

  final String tutorId;
  final String? nombreTutor;

  const JustificantesTutorScreen({
    super.key,
    required this.tutorId,
    this.nombreTutor,
    this.embedded = false,
  });

  @override
  State<JustificantesTutorScreen> createState() =>
      _JustificantesTutorScreenState();
}

class _JustificantesTutorScreenState extends State<JustificantesTutorScreen> {
  final ApiService _apiService = ApiService();
  ApiResult<List<Map<String, dynamic>>>? _result; // null = cargando
  final Set<String> _pendientesEnvio = {}; // ids con revisión en cola offline
  String _filtroEstado = 'pendiente';

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    if (mounted) setState(() => _result = null);
    final r = await _apiService.getJustificantesByTutorResult(widget.tutorId);
    if (!mounted) return;
    setState(() => _result = r);
  }

  List<Map<String, dynamic>> _filtrar(List<Map<String, dynamic>> todos) {
    if (_filtroEstado == 'todos') return todos;
    return todos.where((j) {
      return (j['estado'] ?? 'pendiente').toString().toLowerCase() ==
          _filtroEstado;
    }).toList();
  }

  void _aviso(String texto, {bool error = false}) {
    final scheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(texto),
        backgroundColor: error ? scheme.error : null,
      ),
    );
  }

  /// Diálogo de revisión: devuelve el comentario, o null si se cancela.
  /// Al rechazar el motivo es obligatorio.
  Future<String?> _pedirComentario(
    Map<String, dynamic> justificante,
    bool aprobar,
  ) {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) {
        String? error;
        return StatefulBuilder(
          builder: (ctx, setDlg) => AppDialog(
            title: aprobar ? 'Aprobar justificante' : 'Rechazar justificante',
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Alumno: ${justificante['alumno_nombre'] ?? justificante['alumnoNombre'] ?? ''}',
                  style: Theme.of(ctx).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  label: aprobar
                      ? 'Observaciones (opcional)'
                      : 'Motivo de rechazo (obligatorio)',
                  controller: ctrl,
                  maxLines: 3,
                  errorText: error,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () {
                  final texto = ctrl.text.trim();
                  if (!aprobar && texto.isEmpty) {
                    setDlg(() => error = 'Indica el motivo del rechazo.');
                    return;
                  }
                  Navigator.pop(ctx, texto);
                },
                child: Text(aprobar ? 'Aprobar' : 'Rechazar'),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _revisar(
    Map<String, dynamic> justificante,
    String nuevoEstado,
  ) async {
    final aprobar = nuevoEstado == 'aprobado';
    final comentario = await _pedirComentario(justificante, aprobar);
    if (comentario == null || !mounted) return;

    final justId = justificante['id']?.toString() ?? '';
    final r = await _apiService.revisarJustificanteResult(
      justificanteId: justId,
      tutorId: widget.tutorId,
      nuevoEstado: nuevoEstado,
      comentario: comentario,
    );
    if (!mounted) return;

    if (r.isSuccess) {
      _aviso(aprobar
          ? 'Justificante aprobado y notificado.'
          : 'Justificante rechazado.');
      await _cargar();
    } else if (r.isPending) {
      // Encolado: NO es un éxito, queda "Pendiente de envío".
      _aviso(
          'Pendiente de envío: la revisión se enviará al recuperar conexión.');
      setState(() => _pendientesEnvio.add(justId));
    } else {
      // 403 sin permiso / 409 ya revisado / 422 inválido: mensaje del backend.
      _aviso(r.userMessage, error: true);
      if (r.isConflict) await _cargar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(
      appBar: widget.embedded
          ? null
          : AppTopBar(
              title: 'Revisión de justificantes',
              actions: [
                AppAction(
                  icon: Icons.refresh,
                  label: 'Actualizar',
                  onPressed: _cargar,
                ),
              ],
            ),
      body: AsyncView<List<Map<String, dynamic>>>(
        result: _result,
        onRetry: _cargar,
        isEmpty: (_) => false,
        builder: (context, todos) {
          final items = _filtrar(todos);
          return RefreshIndicator(
            semanticsLabel: 'Actualizar',
            onRefresh: _cargar,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                ContentFrame(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _filtros(todos),
                      const SizedBox(height: AppSpacing.sm),
                      if (items.isEmpty)
                        StateMessageView(
                          icon: Icons.assignment_turned_in_outlined,
                          title: _filtroEstado == 'pendiente'
                              ? 'No hay justificantes pendientes'
                              : 'Sin justificantes en esta categoría',
                        )
                      else
                        for (final j in items) _tarjeta(j),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    return widget.embedded ? scaffold : SessionWrapper(child: scaffold);
  }

  Widget _filtros(List<Map<String, dynamic>> todos) {
    int n(String e) => todos
        .where(
            (j) => (j['estado'] ?? 'pendiente').toString().toLowerCase() == e)
        .length;
    Widget chip(String value, String label, IconData icon) => ChoiceChip(
          avatar: Icon(icon, size: 18),
          label: Text(label),
          selected: _filtroEstado == value,
          onSelected: (_) => setState(() => _filtroEstado = value),
        );
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        chip(
            'pendiente', 'Pendientes (${n('pendiente')})', Icons.hourglass_top),
        chip('aprobado', 'Aprobados', Icons.check_circle),
        chip('rechazado', 'Rechazados', Icons.cancel),
        chip('todos', 'Todos (${todos.length})', Icons.list_alt),
      ],
    );
  }

  Widget _tarjeta(Map<String, dynamic> j) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final sem = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.light;
    final alumno =
        (j['alumno_nombre'] ?? j['alumnoNombre'] ?? 'Alumno').toString();
    final matricula = (j['matricula'] ?? '').toString();
    final grupo = (j['grupo'] ?? '').toString();
    final titulo = (j['titulo'] ?? 'Justificante').toString();
    final asunto = (j['asunto'] ?? '').toString();
    final estado = (j['estado'] ?? 'pendiente').toString().toLowerCase();
    final rawUrls = evidenciaCsv(j);
    final rawFechas = j['fechas_faltas'] ?? j['fechasFaltas'];
    final fechas = rawFechas is List
        ? rawFechas.map((e) => e.toString()).join(', ')
        : (rawFechas?.toString() ?? '');
    final pendienteEnvio = _pendientesEnvio.contains(j['id']?.toString());
    final recibido = parseFechaLocal(j['created_at'] ?? j['createdAt']);
    final comentario =
        (j['comentario_tutor'] ?? j['comentarioTutor'] ?? '').toString();

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(alumno, style: t.titleMedium?.copyWith(color: scheme.primary)),
            Text(
              [
                if (matricula.isNotEmpty) 'Matrícula: $matricula',
                if (grupo.isNotEmpty) 'Grupo $grupo',
              ].join(' · '),
              style: t.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                StatusChip.justificanteOf(context, _estadoDe(estado)),
                if (pendienteEnvio)
                  StatusChip.custom(
                    label: 'PENDIENTE DE ENVÍO',
                    icon: Icons.cloud_upload_outlined,
                    accent: sem.pendiente,
                    textColor: sem.onStatusText,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(titulo, style: t.titleSmall),
            if (asunto.isNotEmpty) Text(asunto, style: t.bodyMedium),
            if (fechas.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text('Fechas: $fechas', style: t.bodyMedium),
            ],
            if (rawUrls.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              EvidencePreviewStrip(rawUrlsCsv: rawUrls),
            ],
            if (comentario.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text('Tu comentario: $comentario',
                  style: t.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
            ],
            if (recibido != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text('Recibido: ${fechaCorta(recibido)} ${horaCorta(recibido)}',
                  style: t.bodySmall),
            ],
            if (estado == 'pendiente' && !pendienteEnvio) ...[
              const SizedBox(height: AppSpacing.sm),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: SecondaryButton(
                      label: 'Rechazar',
                      icon: Icons.close,
                      onPressed: () => _revisar(j, 'rechazado'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: PrimaryButton(
                      label: 'Aprobar',
                      icon: Icons.check,
                      onPressed: () => _revisar(j, 'aprobado'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
