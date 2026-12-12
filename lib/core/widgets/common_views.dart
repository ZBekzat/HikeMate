import 'package:flutter/material.dart';

// Қайта қолданылатын көлденең таңдау чиптері; таңдауды иесіне callback арқылы хабарлайды.
class FilterRow extends StatelessWidget {
  // FilterRow таңдауды өзі сақтамайды: мән мен callback иелік ететін экранда қалады.
  const FilterRow({
    required this.values,
    required this.selected,
    required this.onSelect,
    super.key,
  });
  // values ретін UI тәртібі, selected ағымдағы таңдау, onSelect өзгеріс иесіне беріледі.
  final List<String> values;
  final String selected;
  final ValueChanged<String> onSelect;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 48,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      children: values
          .map(
            (value) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ChoiceChip(
                label: Text(value),
                selected: selected == value,
                // ChoiceChip callback boolean-ы қолданылмайды, әр басылған чиптің мәні жіберіледі.
                onSelected: (_) => onSelect(value),
              ),
            ),
          )
          .toList(),
    ),
  );
}

// Қате мәтіні мен қайталау әрекетін экрандарда біркелкі көрсетеді.
class ErrorPanel extends StatelessWidget {
  // Бірдей retry үлгісі қай feature-де error шықса да интерфейсті таныс етеді.
  const ErrorPanel({required this.message, required this.retry, super.key});
  final String message;
  // Async callback Future қайтарады, бірақ Flutter батырмасы оны await етпей іске қосады.
  final Future<void> Function() retry;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 42),
          const SizedBox(height: 10),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: retry, child: const Text('Retry')),
        ],
      ),
    ),
  );
}

// Нәтиже жоқ кезде түсіндірме және әрекет батырмасын ортақ түрде көрсетеді.
class EmptyPanel extends StatelessWidget {
  // Нәтиже жоқ кездегі белгі, түсіндірме және таңдау әрекетін қайта қолданылатын компонент етеді.
  const EmptyPanel({
    required this.message,
    required this.action,
    required this.onPressed,
    this.enabled = true,
    super.key,
  });
  final String message, action;
  final VoidCallback onPressed;
  // Сақтау жүріп жатса әрекетті өшіріп, қайталанған navigation/CRUD басталуын тежейді.
  final bool enabled;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.hiking, size: 42),
          const SizedBox(height: 10),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: enabled ? onPressed : null,
            child: Text(action),
          ),
        ],
      ),
    ),
  );
}
