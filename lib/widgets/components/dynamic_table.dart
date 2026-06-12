import 'package:flutter/material.dart';

class DynamicTableWidget extends StatelessWidget {
  final Map<String, dynamic> props;

  const DynamicTableWidget({super.key, required this.props});

  @override
  Widget build(BuildContext context) {
    final columns = props['columns'] as List? ?? [];
    final rows = props['rows'] as List? ?? [];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: columns.map((col) {
          final c = col as Map<String, dynamic>;
          return DataColumn(
            label: Text(c['label']?.toString() ?? ''),
          );
        }).toList(),
        rows: rows.map((row) {
          final r = row as List? ?? [];
          return DataRow(
            cells: r.map((cell) {
              return DataCell(Text(cell?.toString() ?? ''));
            }).toList(),
          );
        }).toList(),
      ),
    );
  }
}
