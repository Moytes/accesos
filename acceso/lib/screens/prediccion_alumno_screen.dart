import 'package:flutter/material.dart';
import 'dart:math';
import '../service/api_service.dart';
import '../theme/app_semantic_colors.dart';
import '../theme/app_spacing.dart';
import '../ui/ui.dart';
import '../widgets/common_widgets.dart';

/// Red Neuronal simple para predicción de asistencias
class AttendancePredictor {
  final int inputSize;
  final int hiddenSize;
  final int outputSize;

  late List<List<double>> weightsInputHidden;
  late List<double> biasHidden;
  late List<List<double>> weightsHiddenOutput;
  late List<double> biasOutput;

  final double learningRate;
  final Random _random = Random(42);

  AttendancePredictor({
    this.inputSize = 7,
    this.hiddenSize = 10,
    this.outputSize = 1,
    this.learningRate = 0.1,
  }) {
    _initializeWeights();
  }

  void _initializeWeights() {
    double limitIH = sqrt(6 / (inputSize + hiddenSize));
    double limitHO = sqrt(6 / (hiddenSize + outputSize));

    weightsInputHidden = List.generate(
      inputSize,
      (_) => List.generate(
          hiddenSize, (_) => (_random.nextDouble() * 2 - 1) * limitIH),
    );
    biasHidden = List.generate(hiddenSize, (_) => 0.0);
    weightsHiddenOutput = List.generate(
      hiddenSize,
      (_) => List.generate(
          outputSize, (_) => (_random.nextDouble() * 2 - 1) * limitHO),
    );
    biasOutput = List.generate(outputSize, (_) => 0.0);
  }

  double _sigmoid(double x) => 1.0 / (1.0 + exp(-x.clamp(-500, 500)));
  double _sigmoidDerivative(double x) => x * (1.0 - x);
  double _relu(double x) => x > 0 ? x : 0.0;
  double _reluDerivative(double x) => x > 0 ? 1.0 : 0.0;

  Map<String, dynamic> _forward(List<double> input) {
    List<double> hiddenInput = List.generate(hiddenSize, (j) {
      double sum = biasHidden[j];
      for (int i = 0; i < inputSize; i++) {
        sum += input[i] * weightsInputHidden[i][j];
      }
      return sum;
    });

    List<double> hiddenOutput = hiddenInput.map(_relu).toList();

    List<double> outputInput = List.generate(outputSize, (k) {
      double sum = biasOutput[k];
      for (int j = 0; j < hiddenSize; j++) {
        sum += hiddenOutput[j] * weightsHiddenOutput[j][k];
      }
      return sum;
    });

    return {
      'hiddenOutput': hiddenOutput,
      'output': outputInput.map(_sigmoid).toList(),
    };
  }

  double train(List<List<double>> inputs, List<double> targets,
      {int epochs = 100}) {
    double totalError = 0;

    for (int epoch = 0; epoch < epochs; epoch++) {
      totalError = 0;

      for (int sample = 0; sample < inputs.length; sample++) {
        List<double> input = inputs[sample];
        double target = targets[sample];

        var forward = _forward(input);
        List<double> hiddenOutput = forward['hiddenOutput'];
        List<double> output = forward['output'];

        double error = target - output[0];
        totalError += error * error;

        double outputDelta = error * _sigmoidDerivative(output[0]);

        List<double> hiddenDelta = List.generate(hiddenSize, (j) {
          return outputDelta *
              weightsHiddenOutput[j][0] *
              _reluDerivative(hiddenOutput[j]);
        });

        for (int j = 0; j < hiddenSize; j++) {
          weightsHiddenOutput[j][0] +=
              learningRate * outputDelta * hiddenOutput[j];
        }
        biasOutput[0] += learningRate * outputDelta;

        for (int i = 0; i < inputSize; i++) {
          for (int j = 0; j < hiddenSize; j++) {
            weightsInputHidden[i][j] +=
                learningRate * hiddenDelta[j] * input[i];
          }
        }
        for (int j = 0; j < hiddenSize; j++) {
          biasHidden[j] += learningRate * hiddenDelta[j];
        }
      }
    }

    return totalError / inputs.length;
  }

  double predict(List<double> input) {
    var forward = _forward(input);
    return forward['output'][0];
  }

  static List<double> prepareInput(List<String> asistencias) {
    List<double> input = [];
    int startIndex = asistencias.length > 7 ? asistencias.length - 7 : 0;

    for (int i = 0; i < 7 - (asistencias.length - startIndex); i++) {
      input.add(0.5);
    }

    for (int i = startIndex; i < asistencias.length; i++) {
      String estado = asistencias[i].toLowerCase();
      if (estado == 'presente') {
        input.add(1.0);
      } else if (estado == 'falta') {
        input.add(0.0);
      } else {
        input.add(0.5);
      }
    }

    return input;
  }

  static Map<String, dynamic> prepareTrainingData(List<String> asistencias) {
    List<List<double>> inputs = [];
    List<double> targets = [];

    if (asistencias.length < 8) {
      return {'inputs': inputs, 'targets': targets};
    }

    for (int i = 0; i <= asistencias.length - 8; i++) {
      List<double> input = [];

      for (int j = i; j < i + 7; j++) {
        String estado = asistencias[j].toLowerCase();
        if (estado == 'presente') {
          input.add(1.0);
        } else if (estado == 'falta') {
          input.add(0.0);
        } else {
          input.add(0.5);
        }
      }

      String targetEstado = asistencias[i + 7].toLowerCase();
      targets.add(targetEstado == 'presente' ? 1.0 : 0.0);
      inputs.add(input);
    }

    return {'inputs': inputs, 'targets': targets};
  }
}

// ============================================================================
// PANTALLA DE PREDICCIÓN SIMPLIFICADA
// ============================================================================

class PrediccionAlumnoScreen extends StatefulWidget {
  final String alumnoId;
  final String nombreAlumno;
  final String matricula;
  final String claseId;

  const PrediccionAlumnoScreen({
    Key? key,
    required this.alumnoId,
    required this.nombreAlumno,
    required this.matricula,
    required this.claseId,
  }) : super(key: key);

  @override
  State<PrediccionAlumnoScreen> createState() => _PrediccionAlumnoScreenState();
}

class _PrediccionAlumnoScreenState extends State<PrediccionAlumnoScreen> {
  final ApiService _apiService = ApiService();
  late AttendancePredictor _predictor;

  Map<String, dynamic>? _datosPrediccion;
  bool _isLoadingData = true;
  String? _errorMessage;

  double _prediccion = 0.0;
  bool _isCalculating = false;
  bool _hasCalculated = false;

  @override
  void initState() {
    super.initState();
    _predictor = AttendancePredictor();
    _cargarDatosDelAPI();
  }

  Future<void> _cargarDatosDelAPI() async {
    setState(() {
      _isLoadingData = true;
      _errorMessage = null;
    });

    try {
      final datos = await _apiService.getDatosPrediccionAlumno(
        widget.alumnoId,
        widget.claseId,
      );

      if (datos['success'] == true) {
        setState(() {
          _datosPrediccion = datos;
          _isLoadingData = false;
        });
        // Calcular predicción automáticamente
        _calcularPrediccion();
      } else {
        setState(() {
          _errorMessage = datos['message'] ?? 'Error al cargar datos';
          _isLoadingData = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error de conexión: $e';
        _isLoadingData = false;
      });
    }
  }

  Future<void> _calcularPrediccion() async {
    if (_datosPrediccion == null) return;

    setState(() {
      _isCalculating = true;
    });

    try {
      List<String> asistencias =
          List<String>.from(_datosPrediccion!['asistencias'] ?? []);

      var trainingData = AttendancePredictor.prepareTrainingData(asistencias);
      List<List<double>> inputs = trainingData['inputs'];
      List<double> targets = trainingData['targets'];

      if (inputs.isEmpty) {
        // Si no hay suficientes datos, usar el porcentaje de asistencia
        final estadisticas = _datosPrediccion!['estadisticas'];
        final porcentaje =
            (estadisticas?['porcentajeAsistencia'] ?? 0.0) as double;

        setState(() {
          _prediccion = porcentaje / 100;
          _isCalculating = false;
          _hasCalculated = true;
        });
        return;
      }

      // Entrenar la red
      for (int i = 0; i < 10; i++) {
        _predictor.train(inputs, targets, epochs: 50);
        await Future.delayed(const Duration(milliseconds: 20));
      }

      // Hacer predicción
      List<double> inputPrediccion =
          AttendancePredictor.prepareInput(asistencias);
      double prediccion = _predictor.predict(inputPrediccion);

      setState(() {
        _prediccion = prediccion;
        _isCalculating = false;
        _hasCalculated = true;
      });
    } catch (e) {
      setState(() {
        _isCalculating = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppTopBar(title: 'Predicción de Asistencia'),
      body: _isLoadingData
          ? _buildLoadingState()
          : _errorMessage != null
              ? _buildErrorState()
              : _buildContent(),
    );
  }

  AppSemanticColors get _sem =>
      Theme.of(context).extension<AppSemanticColors>() ??
      AppSemanticColors.light;

  /// Color de relleno (barras, anillo, bordes): decorativo, nunca solo texto.
  Color _accent(double porcentaje) {
    if (porcentaje >= 80) return _sem.presenteText;
    if (porcentaje >= 60) return _sem.retardoAccent;
    return _sem.faltaAccent;
  }

  /// Color de texto con contraste >= 4.5:1 sobre las tarjetas claras.
  Color _textOn(double porcentaje) =>
      porcentaje >= 80 ? _sem.presenteText : _sem.onStatusText;

  Widget _buildLoadingState() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: AppSpacing.md),
          Text('Cargando datos...'),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return StateMessageView(
      icon: Icons.error_outline,
      title: 'No se pudo cargar la predicción',
      message: _errorMessage,
      isError: true,
      onRetry: _cargarDatosDelAPI,
    );
  }

  Widget _buildContent() {
    final estadisticas = _datosPrediccion?['estadisticas'] ?? {};
    final patronSemanal =
        _datosPrediccion?['patronSemanal'] as Map<String, dynamic>? ?? {};
    final fechas = _datosPrediccion?['fechas'] as List? ?? [];
    final asistencias = _datosPrediccion?['asistencias'] as List? ?? [];

    return SingleChildScrollView(
      child: ContentFrame(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildAlumnoCard(estadisticas),
            const SizedBox(height: AppSpacing.md),
            _buildPrediccionCard(),
            const SizedBox(height: AppSpacing.md),
            _buildEstadisticasCard(estadisticas),
            if (patronSemanal.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              _buildPatronSemanalCard(patronSemanal),
            ],
            if (fechas.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              _buildHistorialCard(fechas, asistencias),
            ],
          ],
        ),
      ),
    );
  }

  /// Tarjeta con encabezado (ícono + título) y contenido.
  Widget _card({
    required IconData icon,
    required String title,
    required Widget child,
  }) {
    final t = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Theme.of(context).colorScheme.secondary),
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  child: Semantics(
                    header: true,
                    child: Text(title, style: t.titleMedium),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            child,
          ],
        ),
      ),
    );
  }

  Widget _buildAlumnoCard(Map<String, dynamic> estadisticas) {
    final porcentaje = (estadisticas['porcentajeAsistencia'] ?? 0.0) as double;
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: scheme.primaryContainer,
              foregroundColor: scheme.onPrimaryContainer,
              child: Text(
                widget.nombreAlumno.isNotEmpty
                    ? widget.nombreAlumno[0].toUpperCase()
                    : '?',
                style: t.titleLarge,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.nombreAlumno,
                    style: t.titleMedium,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'Matrícula: ${widget.matricula}',
                    style:
                        t.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            StatusChip.nivelOf(
                context, NivelAsistencia.fromPorcentaje(porcentaje)),
          ],
        ),
      ),
    );
  }

  Widget _buildPrediccionCard() {
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;

    if (_isCalculating || !_hasCalculated) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Center(
            child: Column(
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: AppSpacing.md),
                Text(
                  _isCalculating ? 'Calculando predicción...' : 'Cargando...',
                  style: t.bodyLarge,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final pct = _prediccion * 100;
    final accent = _accent(pct);
    final textoColor = _textOn(pct);

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: accent, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.psychology, color: scheme.secondary, size: 28),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  child: Semantics(
                    header: true,
                    child: Text('Predicción para mañana', style: t.titleLarge),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Semantics(
              label:
                  'Probabilidad de asistir mañana: ${pct.toStringAsFixed(0)} por ciento',
              excludeSemantics: true,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 160,
                    height: 160,
                    child: CircularProgressIndicator(
                      value: _prediccion,
                      strokeWidth: 12,
                      backgroundColor: scheme.surfaceContainerHigh,
                      valueColor: AlwaysStoppedAnimation<Color>(accent),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${pct.toStringAsFixed(0)}%',
                        style: t.displaySmall?.copyWith(
                            color: textoColor, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'probabilidad',
                        style: t.bodyMedium
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              _getTextoPrediccion(_prediccion),
              textAlign: TextAlign.center,
              style: t.titleLarge
                  ?.copyWith(color: textoColor, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(
                children: [
                  Icon(Icons.lightbulb_outline, color: scheme.secondary),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(_getRecomendacion(), style: t.bodyMedium),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEstadisticasCard(Map<String, dynamic> estadisticas) {
    final totalPresentes = estadisticas['totalPresentes'] ?? 0;
    final totalFaltas = estadisticas['totalFaltas'] ?? 0;
    final totalClases = estadisticas['totalClases'] ?? 0;
    final rachaActual = estadisticas['rachaActual'] ?? 0;
    final mejorRacha = estadisticas['mejorRacha'] ?? 0;
    final tendencia = estadisticas['tendencia'] ?? 'Sin datos';
    final scheme = Theme.of(context).colorScheme;

    return _card(
      icon: Icons.bar_chart,
      title: 'Estadísticas',
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                  child: _buildStatItem('Presentes', totalPresentes.toString(),
                      _sem.presenteText, Icons.check_circle)),
              Expanded(
                  child: _buildStatItem('Faltas', totalFaltas.toString(),
                      _sem.faltaAccent, Icons.cancel)),
              Expanded(
                  child: _buildStatItem('Total', totalClases.toString(),
                      scheme.secondary, Icons.calendar_today)),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                  child: _buildStatItem(
                      'Racha',
                      _formatRacha(rachaActual),
                      rachaActual >= 0 ? _sem.presenteText : _sem.faltaAccent,
                      Icons.local_fire_department)),
              Expanded(
                  child: _buildStatItem('Mejor', '$mejorRacha días',
                      _sem.retardoAccent, Icons.emoji_events)),
              Expanded(
                  child: _buildStatItem('Tendencia', tendencia,
                      _getTendenciaColor(tendencia), Icons.trending_up)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(
      String label, String value, Color color, IconData icon) {
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: AppSpacing.xs),
          Text(
            value,
            style: t.bodyMedium?.copyWith(
                color: scheme.onSurface, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            label,
            style: t.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildPatronSemanalCard(Map<String, dynamic> patron) {
    return _card(
      icon: Icons.calendar_view_week,
      title: 'Patrón Semanal',
      child: Column(
        children: [
          ...['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes']
              .where((dia) => patron.containsKey(dia))
              .map((dia) => _buildDiaBar(dia, (patron[dia] as num).toDouble())),
        ],
      ),
    );
  }

  Widget _buildDiaBar(String dia, double porcentaje) {
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs + 2),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            child: Text(dia,
                style: t.bodyMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          ),
          Expanded(
            child: Stack(
              children: [
                Container(
                  height: 24,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                ),
                FractionallySizedBox(
                  widthFactor: (porcentaje / 100).clamp(0.0, 1.0),
                  child: Container(
                    height: 24,
                    decoration: BoxDecoration(
                      color: _accent(porcentaje),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          SizedBox(
            width: 48,
            child: Text(
              '${porcentaje.toStringAsFixed(0)}%',
              textAlign: TextAlign.end,
              style: t.bodyMedium?.copyWith(
                  color: _textOn(porcentaje), fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistorialCard(List fechas, List asistencias) {
    int totalMostrar = fechas.length > 14 ? 14 : fechas.length;

    return _card(
      icon: Icons.history,
      title: 'Historial Reciente',
      child: Wrap(
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.xs,
        children: List.generate(totalMostrar, (index) {
          int reverseIndex = fechas.length - 1 - index;
          return _buildHistorialItem(
            fechas[reverseIndex].toString(),
            asistencias[reverseIndex].toString(),
          );
        }),
      ),
    );
  }

  Widget _buildHistorialItem(String fecha, String estado) {
    final scheme = Theme.of(context).colorScheme;
    Color color;
    IconData icon;
    String etiqueta;

    switch (estado.toLowerCase()) {
      case 'presente':
        color = _sem.presenteText;
        icon = Icons.check;
        etiqueta = 'presente';
        break;
      case 'falta':
        color = _sem.faltaAccent;
        icon = Icons.close;
        etiqueta = 'falta';
        break;
      default:
        color = scheme.outline;
        icon = Icons.remove;
        etiqueta = estado.toLowerCase();
    }

    String fechaFormateada;
    try {
      DateTime date = DateTime.parse(fecha);
      fechaFormateada = '${date.day}/${date.month}';
    } catch (e) {
      fechaFormateada = fecha;
    }

    return Semantics(
      label: '$fechaFormateada: $etiqueta',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(color: color, width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 16),
            const SizedBox(width: AppSpacing.xxs),
            Text(
              fechaFormateada,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurface, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  String _getTextoPrediccion(double prediccion) {
    if (prediccion >= 0.8) return 'Muy probable que asista';
    if (prediccion >= 0.6) return 'Probable que asista';
    if (prediccion >= 0.4) return 'Puede asistir o no';
    if (prediccion >= 0.2) return 'Probable que falte';
    return 'Muy probable que falte';
  }

  String _formatRacha(int racha) {
    if (racha == 0) return '0';
    if (racha > 0) return '+$racha';
    return '${racha.abs()} F';
  }

  Color _getTendenciaColor(String tendencia) {
    if (tendencia.contains('↑')) return _sem.presenteText;
    if (tendencia.contains('↓')) return _sem.faltaAccent;
    return Theme.of(context).colorScheme.secondary;
  }

  String _getRecomendacion() {
    if (_prediccion >= 0.8) {
      return 'El alumno muestra un patrón consistente de asistencia.';
    } else if (_prediccion >= 0.6) {
      return 'Buena probabilidad de asistir mañana.';
    } else if (_prediccion >= 0.4) {
      return 'Patrón irregular. Se recomienda seguimiento.';
    } else if (_prediccion >= 0.2) {
      return 'Alta probabilidad de inasistencia. Contactar al alumno.';
    } else {
      return 'Patrón de inasistencias frecuentes. Requiere atención.';
    }
  }
}
