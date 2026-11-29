import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import '../service/api_service.dart';
import '../service/connectivity_service.dart';
import '../service/session_wrapper.dart';
import '../theme/app_colors.dart';
import '../widgets/admin_ui_components.dart';

class RegistrarVisitaScreen extends StatefulWidget {
  final String adminId;

  const RegistrarVisitaScreen({
    super.key,
    required this.adminId,
  });

  @override
  State<RegistrarVisitaScreen> createState() => _RegistrarVisitaScreenState();
}

class _RegistrarVisitaScreenState extends State<RegistrarVisitaScreen> {
  final ApiService _apiService = ApiService();
  final _formKey = GlobalKey<FormState>();

  final _nombreCtrl = TextEditingController();
  final _correoCtrl = TextEditingController();
  final _empresaCtrl = TextEditingController();
  final _cargoCtrl = TextEditingController();
  final _motivoCtrl = TextEditingController();
  final _contactoCtrl = TextEditingController();

  DateTime _fechaInicio = DateUtils.dateOnly(DateTime.now());
  DateTime _fechaFin = DateUtils.dateOnly(DateTime.now());
  bool _todoElDia = false;
  TimeOfDay _horaInicio = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _horaFin = const TimeOfDay(hour: 20, minute: 0);
  bool _isSubmitting = false;

  int get _diasVigencia => _fechaFin.difference(_fechaInicio).inDays + 1;
  int get _usosMaximos => (_diasVigencia * 20).clamp(20, 500);
  bool get _horarioValido =>
      _todoElDia ||
      (_horaFin.hour * 60 + _horaFin.minute) >
          (_horaInicio.hour * 60 + _horaInicio.minute);

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _correoCtrl.dispose();
    _empresaCtrl.dispose();
    _cargoCtrl.dispose();
    _motivoCtrl.dispose();
    _contactoCtrl.dispose();
    super.dispose();
  }

  String _formatTime(TimeOfDay t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String _formatFecha(DateTime d) => DateFormat('dd/MM/yyyy').format(d);

  String _rangoFechasTexto([DateTime? inicio, DateTime? fin]) {
    final i = inicio ?? _fechaInicio;
    final f = fin ?? _fechaFin;
    if (f.isAfter(i)) {
      return '${_formatFecha(i)} al ${_formatFecha(f)}';
    }
    return _formatFecha(i);
  }

  void _aplicarDuracionRapida(int dias) {
    setState(() {
      _fechaFin = _fechaInicio.add(Duration(days: dias - 1));
    });
  }

  Future<void> _pickDateRange() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final minDate = today.subtract(const Duration(days: 1));
    final maxDate = today.add(const Duration(days: 180));
    final safeStart = _fechaInicio.isBefore(minDate) ? minDate : _fechaInicio;
    final safeEnd = _fechaFin.isBefore(safeStart)
        ? safeStart
        : (_fechaFin.isAfter(maxDate) ? maxDate : _fechaFin);

    final picked = await showDateRangePicker(
      context: context,
      firstDate: minDate,
      lastDate: maxDate,
      initialDateRange: DateTimeRange(start: safeStart, end: safeEnd),
      helpText: 'Selecciona vigencia del pase',
      cancelText: 'Cancelar',
      confirmText: 'Aplicar',
      saveText: 'Aplicar',
      fieldStartLabelText: 'Desde',
      fieldEndLabelText: 'Hasta',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.primaryDark,
            onPrimary: Colors.white,
            secondary: AppColors.brightBlue,
            surface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );

    if (picked == null || !mounted) return;
    final start = DateUtils.dateOnly(picked.start);
    var end = DateUtils.dateOnly(picked.end);
    final diffDays = end.difference(start).inDays + 1;
    if (diffDays > 30) {
      end = start.add(const Duration(days: 29));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'La vigencia máxima de una visita es de 30 días. Se ajustó al límite permitido.',
          ),
          backgroundColor: AppColors.warning,
        ),
      );
    }

    setState(() {
      _fechaInicio = start;
      _fechaFin = end;
    });
  }

  Future<void> _pickSingleDate(bool isStart) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final minDate =
        isStart ? today.subtract(const Duration(days: 1)) : _fechaInicio;
    final maxDate = isStart
        ? today.add(const Duration(days: 180))
        : _fechaInicio.add(const Duration(days: 29));

    var initial = isStart ? _fechaInicio : _fechaFin;
    if (initial.isBefore(minDate)) initial = minDate;
    if (initial.isAfter(maxDate)) initial = maxDate;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: minDate,
      lastDate: maxDate,
      helpText: isStart ? 'Fecha de inicio' : 'Fecha de fin (máx. 30 días)',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.primaryDark,
            onPrimary: Colors.white,
            secondary: AppColors.brightBlue,
            surface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );

    if (picked == null || !mounted) return;
    final cleanPicked = DateUtils.dateOnly(picked);
    setState(() {
      if (isStart) {
        _fechaInicio = cleanPicked;
        if (_fechaFin.isBefore(_fechaInicio)) {
          _fechaFin = _fechaInicio;
        } else if (_fechaFin.difference(_fechaInicio).inDays + 1 > 30) {
          _fechaFin = _fechaInicio.add(const Duration(days: 29));
        }
      } else {
        _fechaFin = cleanPicked;
      }
    });
  }

  Future<void> _pickTime(bool isStart) async {
    final initial = isStart ? _horaInicio : _horaFin;
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.primaryDark,
            onPrimary: Colors.white,
            secondary: AppColors.brightBlue,
            surface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        if (isStart) {
          _horaInicio = picked;
        } else {
          _horaFin = picked;
        }
      });
    }
  }

  InputDecoration _inputDeco(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, size: 20, color: AppColors.primary),
      filled: true,
      fillColor: AppColors.surfaceSoftBlue.withAlpha(110),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primaryDark, width: 1.6),
      ),
    );
  }

  Widget _buildCard({required Widget child}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(12),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildSectionTitle(IconData icon, String title, {Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: AppColors.primaryDark.withAlpha(20),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: AppColors.primaryDark),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.bold,
                color: AppColors.primaryDark,
              ),
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  Widget _buildDurationChip(int dias, String label) {
    final selected = _diasVigencia == dias;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppColors.primaryDark,
      backgroundColor: AppColors.surfaceSoftBlue,
      checkmarkColor: Colors.white,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppColors.primaryDark,
        fontWeight: FontWeight.w600,
        fontSize: 12.5,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      onSelected: (_) => _aplicarDuracionRapida(dias),
    );
  }

  Widget _buildDateBox({
    required String label,
    required DateTime date,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.surfaceSoftBlue,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.primary.withAlpha(45)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[700],
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_rounded,
                    size: 14,
                    color: AppColors.primaryDark,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      _formatFecha(date),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTimeBox({
    required String label,
    required TimeOfDay time,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _horarioValido
                  ? AppColors.primary.withAlpha(60)
                  : AppColors.dangerRed,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: _horarioValido
                    ? AppColors.primaryDark
                    : AppColors.dangerRed,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey[600],
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      _formatTime(time),
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: _horarioValido
                            ? AppColors.primaryDark
                            : AppColors.dangerRed,
                      ),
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

  Future<void> _registrar() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_horarioValido) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('La hora de fin debe ser mayor a la hora de inicio.'),
          backgroundColor: AppColors.dangerRed,
        ),
      );
      return;
    }
    if (!ConnectivityService().isOnline.value) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Se requiere conexión a internet para registrar visitas.'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    final fechaInicioSnap = _fechaInicio;
    final fechaFinSnap = _fechaFin;
    final diasSnap = _diasVigencia;
    final usosSnap = _usosMaximos;
    final todoElDiaSnap = _todoElDia;
    final hiStr = todoElDiaSnap ? null : _formatTime(_horaInicio);
    final hfStr = todoElDiaSnap ? null : _formatTime(_horaFin);
    final horarioTexto =
        todoElDiaSnap ? 'Todo el día (00:00 - 23:59)' : '$hiStr - $hfStr';
    final rangoTexto = _rangoFechasTexto(fechaInicioSnap, fechaFinSnap);

    setState(() => _isSubmitting = true);
    final res = await _apiService.registrarVisita(
      nombre: _nombreCtrl.text.trim(),
      correo: _correoCtrl.text.trim(),
      empresa: _empresaCtrl.text.trim(),
      cargo: _cargoCtrl.text.trim(),
      motivo: _motivoCtrl.text.trim(),
      contactoInterno: _contactoCtrl.text.trim(),
      fechaVisita: fechaInicioSnap,
      fechaFin: fechaFinSnap,
      diasVigencia: diasSnap,
      horaInicio: hiStr,
      horaFin: hfStr,
      registradoPor: widget.adminId,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    final ok = res['success'] == true ||
        res['id'] != null ||
        res['qr_codigo'] != null ||
        res['qrCodigo'] != null;

    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['message']?.toString() ??
                _apiService.lastError ??
                'No se pudo registrar la visita.',
          ),
          backgroundColor: AppColors.dangerRed,
        ),
      );
      return;
    }

    final visitorName = _nombreCtrl.text.trim();
    final company = _empresaCtrl.text.trim();
    final qrCode = (res['qr_codigo'] ??
            res['qrCodigo'] ??
            res['codigo'] ??
            res['id'] ??
            '')
        .toString();
    final diasResp = int.tryParse('${res['dias_vigencia'] ?? ''}') ?? diasSnap;
    final usosResp = int.tryParse('${res['usos_maximos'] ?? ''}') ?? usosSnap;

    _nombreCtrl.clear();
    _correoCtrl.clear();
    _empresaCtrl.clear();
    _cargoCtrl.clear();
    _motivoCtrl.clear();
    _contactoCtrl.clear();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(Icons.verified_rounded, color: AppColors.success),
            SizedBox(width: 8),
            Expanded(child: Text('Visita Registrada')),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$visitorName ($company)',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSoftBlue,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    Text(
                      '$rangoTexto (${diasResp == 1 ? "1 día" : "$diasResp días"})',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$horarioTexto · Hasta $usosResp accesos',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11.5, color: Colors.grey[700]),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (qrCode.isNotEmpty)
                QrImageView(
                  data: qrCode,
                  version: QrVersions.auto,
                  size: 190,
                  eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: AppColors.primaryDark,
                  ),
                ),
              const SizedBox(height: 8),
              SelectableText(
                'Código de acceso: $qrCode',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryDark,
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (qrCode.isNotEmpty)
            TextButton.icon(
              onPressed: () {
                Share.share(
                  'Pase de Acceso CONTROL+\n'
                  'Visitante: $visitorName ($company)\n'
                  'Vigencia: $rangoTexto (${diasResp == 1 ? "1 día" : "$diasResp días"})\n'
                  'Horario: $horarioTexto\n'
                  'Código QR: $qrCode',
                );
              },
              icon: const Icon(Icons.share),
              label: const Text('Compartir Pase'),
            ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryDark,
              foregroundColor: Colors.white,
            ),
            child: const Text('Listo'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPersonalizado = ![1, 2, 3, 7].contains(_diasVigencia);
    final horarioResumen = _todoElDia
        ? 'Todo el día'
        : '${_formatTime(_horaInicio)} - ${_formatTime(_horaFin)}';

    return SessionWrapper(
      child: Scaffold(
        backgroundColor: AppColors.surfaceLight,
        appBar: AppBar(
          backgroundColor: AppColors.primaryDark,
          foregroundColor: Colors.white,
          title: const Text('Registrar Visita'),
        ),
        body: ResponsiveContainer(
          padding: EdgeInsets.zero,
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // 1. Datos del visitante
                _buildCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSectionTitle(
                        Icons.badge_outlined,
                        'Datos del visitante',
                      ),
                      TextFormField(
                        controller: _nombreCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: _inputDeco(
                          'Nombre completo del visitante',
                          Icons.person_outline,
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Campo requerido'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _correoCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: _inputDeco(
                          'Correo electrónico',
                          Icons.email_outlined,
                        ),
                        validator: (v) =>
                            (v == null || !v.contains('@')) ? 'Correo inválido' : null,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _empresaCtrl,
                              decoration: _inputDeco(
                                'Empresa',
                                Icons.business_outlined,
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'Requerido'
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: _cargoCtrl,
                              decoration: _inputDeco(
                                'Cargo / Puesto',
                                Icons.work_outline,
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'Requerido'
                                  : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _contactoCtrl,
                        decoration: _inputDeco(
                          'Persona o área que visita',
                          Icons.support_agent_outlined,
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Campo requerido'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _motivoCtrl,
                        maxLines: 2,
                        decoration: _inputDeco(
                          'Motivo de la visita',
                          Icons.notes_outlined,
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Campo requerido'
                            : null,
                      ),
                    ],
                  ),
                ),

                // 2. Vigencia del pase (calendario multi-día)
                _buildCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSectionTitle(
                        Icons.date_range_rounded,
                        'Vigencia del pase',
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryDark.withAlpha(20),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _diasVigencia == 1
                                ? '1 día'
                                : '$_diasVigencia días',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _buildDurationChip(1, '1 día'),
                          _buildDurationChip(2, '2 días'),
                          _buildDurationChip(3, '3 días'),
                          _buildDurationChip(7, '1 semana'),
                          ChoiceChip(
                            label: Text(
                              isPersonalizado
                                  ? 'Rango ($_diasVigencia d)'
                                  : 'Rango',
                            ),
                            selected: isPersonalizado,
                            selectedColor: AppColors.primaryDark,
                            backgroundColor: AppColors.surfaceSoftBlue,
                            checkmarkColor: Colors.white,
                            labelStyle: TextStyle(
                              color: isPersonalizado
                                  ? Colors.white
                                  : AppColors.primaryDark,
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            onSelected: (_) => _pickDateRange(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _buildDateBox(
                            label: 'Desde',
                            date: _fechaInicio,
                            onTap: () => _pickSingleDate(true),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 8),
                            child: Icon(
                              Icons.arrow_forward_rounded,
                              size: 18,
                              color: AppColors.primary,
                            ),
                          ),
                          _buildDateBox(
                            label: 'Hasta',
                            date: _fechaFin,
                            onTap: () => _pickSingleDate(false),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _pickDateRange,
                          icon: const Icon(Icons.calendar_month_rounded, size: 18),
                          label: const Text('Elegir rango en calendario'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primaryDark,
                            side: BorderSide(
                              color: AppColors.primaryDark.withAlpha(90),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 3. Horario diario y resumen
                _buildCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSectionTitle(
                        Icons.schedule_rounded,
                        'Horario diario permitido',
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Acceso todo el día',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        subtitle: Text(
                          'Sin restricción de horario (00:00 - 23:59)',
                          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                        ),
                        activeColor: AppColors.primaryDark,
                        value: _todoElDia,
                        onChanged: (v) => setState(() => _todoElDia = v),
                      ),
                      if (!_todoElDia) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            _buildTimeBox(
                              label: 'Entrada',
                              time: _horaInicio,
                              icon: Icons.access_time,
                              onTap: () => _pickTime(true),
                            ),
                            const SizedBox(width: 10),
                            _buildTimeBox(
                              label: 'Salida',
                              time: _horaFin,
                              icon: Icons.access_time_filled,
                              onTap: () => _pickTime(false),
                            ),
                          ],
                        ),
                        if (!_horarioValido) ...[
                          const SizedBox(height: 8),
                          const Row(
                            children: [
                              Icon(
                                Icons.error_outline,
                                size: 16,
                                color: AppColors.dangerRed,
                              ),
                              SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'La hora de salida debe ser mayor a la de entrada.',
                                  style: TextStyle(
                                    color: AppColors.dangerRed,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSoftBlue,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.brightBlue.withAlpha(80),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.info_outline_rounded,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${_diasVigencia == 1 ? "1 día" : "$_diasVigencia días"} (${_rangoFechasTexto()}) · $horarioResumen\n'
                                'Hasta $_usosMaximos accesos (entradas y salidas libres en vigencia).',
                                style: const TextStyle(
                                  fontSize: 12,
                                  height: 1.35,
                                  color: AppColors.primaryDark,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 4),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed:
                        (_isSubmitting || !_horarioValido) ? null : _registrar,
                    icon: _isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.qr_code_2),
                    label: Text(
                      _isSubmitting
                          ? 'Registrando...'
                          : 'Generar Pase QR de Visita',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryDark,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.grey.shade400,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
