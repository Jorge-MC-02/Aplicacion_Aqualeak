import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/event_log.dart';

class HistoryTab extends StatefulWidget {
  final List<SystemEventLog> logs;
  final Function(Set<String> ids) onDeleteLogs;

  const HistoryTab({
    super.key,
    required this.logs,
    required this.onDeleteLogs,
  });

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  final Set<String> _selectedIds = {};
  EventCategory? _selectedCategory;

  bool get _isSelectionMode => _selectedIds.isNotEmpty;

  List<SystemEventLog> get _filteredLogs {
    if (_selectedCategory == null) return widget.logs;
    return widget.logs
        .where((log) => log.category == _selectedCategory)
        .toList();
  }

  void _toggleSelection(String id) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _selectAll() {
    final visible = _filteredLogs;
    final allVisibleSelected =
        visible.isNotEmpty && visible.every((e) => _selectedIds.contains(e.id));

    setState(() {
      if (allVisibleSelected) {
        _selectedIds.removeAll(visible.map((e) => e.id));
      } else {
        _selectedIds.addAll(visible.map((e) => e.id));
      }
    });
  }

  Future<void> _confirmDelete(Set<String> idsToDelete) async {
    HapticFeedback.mediumImpact();
    final int count = idsToDelete.length;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151E32),
        title: Text(
          count == 1 ? '¿Eliminar este registro?' : '¿Eliminar $count registros?',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Esta acción borrará los eventos seleccionados de la bitácora.',
          style: TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      widget.onDeleteLogs(idsToDelete);
      setState(() {
        _selectedIds.removeAll(idsToDelete);
      });
    }
  }

  void _showEventDetails(SystemEventLog item, Color color, IconData icon) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF151E32),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      Text(
                        '${item.date} • ${item.timestamp}',
                        style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 12),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Color(0xFFEF4444)),
                  tooltip: 'Eliminar registro',
                  onPressed: () {
                    Navigator.pop(ctx);
                    _confirmDelete({item.id});
                  },
                ),
              ],
            ),
            const Divider(color: Colors.white12, height: 24),
            _detailRow('Descripción', item.description),
            const SizedBox(height: 10),
            _detailRow('Fecha y Hora Exacta', '${item.date} a las ${item.timestamp}'),
            const SizedBox(height: 10),
            _detailRow('Origen / Nodo', item.source),
            const SizedBox(height: 10),
            if (item.durationSeconds != null) ...[
              _detailRow(
                'Duración de la alerta',
                _fmtDuration(item.durationSeconds!),
              ),
              const SizedBox(height: 10),
            ],
            _detailRow('Parámetros Técnicos', item.details),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  String _fmtDuration(int s) {
    if (s < 60) return '$s s';
    final m = s ~/ 60;
    final r = s % 60;
    if (m < 60) return '$m min $r s';
    return '${m ~/ 60} h ${m % 60} min';
  }

  Widget _detailRow(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            color: Colors.white54,
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: const TextStyle(color: Colors.white, fontSize: 13),
        ),
      ],
    );
  }

  Widget _buildFilterChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          _filterChip(label: 'Todos', category: null),
          const SizedBox(width: 8),
          _filterChip(label: 'Fugas', category: EventCategory.leak),
          const SizedBox(width: 8),
          _filterChip(label: 'Válvulas', category: EventCategory.valve),
          const SizedBox(width: 8),
          _filterChip(label: 'RFID', category: EventCategory.rfid),
        ],
      ),
    );
  }

  Widget _filterChip({required String label, required EventCategory? category}) {
    final bool selected = _selectedCategory == category;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: selected,
      selectedColor: const Color(0xFF3B82F6),
      backgroundColor: const Color(0xFF151E32),
      labelStyle: TextStyle(
        color: selected ? Colors.white : Colors.white70,
        fontWeight: selected ? FontWeight.bold : FontWeight.normal,
      ),
      side: BorderSide(
        color: selected ? const Color(0xFF3B82F6) : Colors.white12,
      ),
      onSelected: (_) {
        setState(() {
          _selectedCategory = category;
          _selectedIds.clear();
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.logs.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history_toggle_off, size: 48, color: Colors.white24),
            SizedBox(height: 12),
            Text(
              'Sin eventos registrados en la bitácora',
              style: TextStyle(color: Colors.white54, fontSize: 14),
            ),
          ],
        ),
      );
    }

    final visibleLogs = _filteredLogs;
    final allVisibleSelected =
        visibleLogs.isNotEmpty && visibleLogs.every((e) => _selectedIds.contains(e.id));

    return Column(
      children: [
        _buildFilterChips(),

        // Barra superior de selección múltiple y borrado por lote
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: const Color(0xFF0F172A),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _isSelectionMode
                    ? '${_selectedIds.length} seleccionado(s)'
                    : 'Mostrando: ${visibleLogs.length} de ${widget.logs.length}',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Row(
                children: [
                  if (visibleLogs.isNotEmpty)
                    TextButton.icon(
                      onPressed: _selectAll,
                      icon: Icon(
                        allVisibleSelected ? Icons.deselect : Icons.select_all,
                        size: 16,
                        color: const Color(0xFF3B82F6),
                      ),
                      label: Text(
                        allVisibleSelected ? 'Deseleccionar' : 'Seleccionar varios',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF3B82F6)),
                      ),
                    ),
                  if (_isSelectionMode) ...[
                    const SizedBox(width: 6),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFEF4444),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      ),
                      onPressed: () => _confirmDelete(Set.from(_selectedIds)),
                      icon: const Icon(Icons.delete, size: 15, color: Colors.white),
                      label: Text(
                        'Borrar (${_selectedIds.length})',
                        style: const TextStyle(fontSize: 12, color: Colors.white),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),

        // Lista de eventos
        Expanded(
          child: visibleLogs.isEmpty
              ? const Center(
                  child: Text(
                    'No hay eventos para este filtro',
                    style: TextStyle(color: Colors.white54, fontSize: 13),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: visibleLogs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = visibleLogs[index];
                    final bool isSelected = _selectedIds.contains(item.id);

                    IconData icon;
                    Color color;

                    switch (item.category) {
                      case EventCategory.leak:
                        icon = Icons.water_damage_outlined;
                        color = const Color(0xFFEF4444);
                        break;
                      case EventCategory.valve:
                        icon = Icons.settings_input_component;
                        color = const Color(0xFFF59E0B);
                        break;
                      case EventCategory.rfid:
                        icon = Icons.contactless;
                        color = const Color(0xFF38BDF8);
                        break;
                    }

                    return InkWell(
                      onTap: () {
                        if (_isSelectionMode) {
                          _toggleSelection(item.id);
                        } else {
                          _showEventDetails(item, color, icon);
                        }
                      },
                      onLongPress: () => _toggleSelection(item.id),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF3B82F6).withValues(alpha: 0.15)
                              : const Color(0xFF151E32),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFF3B82F6)
                                : (item.isCritical
                                    ? color.withValues(alpha: 0.5)
                                    : Colors.white10),
                            width: isSelected ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            if (_isSelectionMode)
                              Checkbox(
                                value: isSelected,
                                activeColor: const Color(0xFF3B82F6),
                                onChanged: (_) => _toggleSelection(item.id),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(icon, color: color, size: 20),
                              ),
                            const SizedBox(width: 12),

                            // Detalles del evento
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    item.description,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 11,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 4,
                                    children: [
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.calendar_today,
                                            size: 11,
                                            color: Colors.white38,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            item.date,
                                            style: const TextStyle(
                                              color: Colors.white54,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ],
                                      ),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.access_time,
                                            size: 11,
                                            color: Colors.white38,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            item.timestamp,
                                            style: const TextStyle(
                                              color: Colors.white54,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ],
                                      ),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.memory,
                                            size: 11,
                                            color: Color(0xFF38BDF8),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            item.source,
                                            style: const TextStyle(
                                              color: Color(0xFF38BDF8),
                                              fontSize: 10,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                            // Botón individual de borrar
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline,
                                color: Colors.white38,
                                size: 20,
                              ),
                              tooltip: 'Eliminar registro',
                              onPressed: () => _confirmDelete({item.id}),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}