import 'package:flutter/material.dart';
import 'package:teqbae_task/core/time/calendar_date.dart';
import 'package:teqbae_task/core/utils/formatters.dart';

/// A small tear-off calendar page.
class CalendarIcon extends StatelessWidget {
  const CalendarIcon(this.date, {super.key});

  final CalendarDate date;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(6),
    child: SizedBox(
      width: 32,
      height: 36,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(height: 11, color: Colors.red.shade600),
          Expanded(
            child: ColoredBox(
              color: Color(0xFFEDEFF3),
              child: Center(
                child: Text(
                  '${date.day}',
                  semanticsLabel: formatDay(date),
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1,
                    fontWeight: FontWeight.w700,
                    color: Colors.black,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
