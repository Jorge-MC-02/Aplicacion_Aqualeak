import 'package:flutter/material.dart';

class AllowedFlowCard extends StatefulWidget {
  final double currentLimit;
  final ValueChanged<double> onLimitSaved;

  const AllowedFlowCard({
    super.key,
    required this.currentLimit,
    required this.onLimitSaved,
  });

  @override
  State<AllowedFlowCard> createState() => _AllowedFlowCardState();
}

class _AllowedFlowCardState extends State<AllowedFlowCard> {
  late double _draftLimit;

  @override
  void initState() {
    super.initState();
    _draftLimit = widget.currentLimit;
  }

  @override
  void didUpdateWidget(covariant AllowedFlowCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentLimit != widget.currentLimit) {
      _draftLimit = widget.currentLimit;
    }
  }

  void _stepLimit(double delta) {
    setState(() {
      _draftLimit = (_draftLimit + delta).clamp(1.0, 20.0);
      _draftLimit = double.parse(_draftLimit.toStringAsFixed(1));
    });
  }

  Future<void> _openExactValueDialog() async {
    final controller = TextEditingController(text: _draftLimit.toStringAsFixed(1));
    final result = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151E32),
        title: const Text(
          'Caudal Permitido Exacto',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Límite en L/min (1.0 - 20.0)',
            suffixText: 'L/min',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF3B82F6)),
            onPressed: () {
              final parsed = double.tryParse(controller.text.replaceAll(',', '.'));
              if (parsed != null && parsed >= 1.0 && parsed <= 20.0) {
                Navigator.pop(ctx, double.parse(parsed.toStringAsFixed(1)));
              }
            },
            child: const Text('Aplicar', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (result != null) {
      setState(() => _draftLimit = result);
      widget.onLimitSaved(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool hasUnsavedChanges = (_draftLimit - widget.currentLimit).abs() > 0.01;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF151E32),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.tune, color: Color(0xFF38BDF8), size: 18),
                  SizedBox(width: 8),
                  Text(
                    'Caudal Máximo Permitido',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ],
              ),
              InkWell(
                onTap: _openExactValueDialog,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0B1120),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    '${_draftLimit.toStringAsFixed(1)} L/min',
                    style: const TextStyle(
                      color: Color(0xFF38BDF8),
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Umbral activo en sistema: ${widget.currentLimit.toStringAsFixed(1)} L/min • Toca el valor para escribirlo',
            style: const TextStyle(color: Colors.white54, fontSize: 11),
          ),
          const SizedBox(height: 8),

          // Control deslizante + botones de ajuste fino
          Row(
            children: [
              IconButton(
                onPressed: () => _stepLimit(-0.5),
                icon: const Icon(Icons.remove_circle_outline, color: Colors.white70, size: 20),
                tooltip: 'Reducir 0.5 L/min',
              ),
              Expanded(
                child: Slider(
                  value: _draftLimit,
                  min: 1.0,
                  max: 20.0,
                  activeColor: const Color(0xFF3B82F6),
                  inactiveColor: Colors.white12,
                  onChanged: (val) {
                    setState(() {
                      _draftLimit = double.parse(val.toStringAsFixed(1));
                    });
                  },
                ),
              ),
              IconButton(
                onPressed: () => _stepLimit(0.5),
                icon: const Icon(Icons.add_circle_outline, color: Colors.white70, size: 20),
                tooltip: 'Aumentar 0.5 L/min',
              ),
            ],
          ),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Rango: 1.0 – 20.0 L/min',
                style: TextStyle(color: Colors.white38, fontSize: 10),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: hasUnsavedChanges
                      ? const Color(0xFF10B981)
                      : const Color(0xFF1E293B),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                ),
                onPressed: () {
                  widget.onLimitSaved(_draftLimit);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Caudal permitido guardado: ${_draftLimit.toStringAsFixed(1)} L/min',
                      ),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
                icon: const Icon(Icons.check, size: 15, color: Colors.white),
                label: Text(
                  hasUnsavedChanges ? 'Guardar Límite' : 'Límite Guardado',
                  style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}