import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:rusttest3/src/native_bindings.g.dart';

void main() {
  runApp(const App());
}

/// {@template main}
/// App widget.
/// {@endtemplate}
class App extends StatelessWidget {
  /// {@macro main}
  const App({
    super.key, // ignore: unused_element_parameter
  });

  @override
  Widget build(BuildContext context) => MaterialApp(home: RustTest());
}

/// {@template main}
/// RustTest widget.
/// {@endtemplate}
class RustTest extends StatefulWidget {
  /// {@macro main}
  const RustTest({
    super.key, // ignore: unused_element_parameter
  });

  @override
  State<RustTest> createState() => _RustTestState();
}

/// State for widget RustTest.
class _RustTestState extends State<RustTest> {
  int? _randomValue;
  int? _counter;

  /* #region Lifecycle */
  @override
  void initState() {
    super.initState();
    // Initial state initialization
    _counter = counter_value();
  }

  @override
  void dispose() {
    // Permanent removal of a tree stent
    super.dispose();
  }
  /* #endregion */

  void _randomAddition() {
    final rnd = Random();
    _randomValue = native_add(rnd.nextInt(10), rnd.nextInt(10));
    setState(() {});
  }

  void _increment() {
    // counter_add прибавляет delta к счётчику в Rust и возвращает новое значение.
    _counter = counter_add(1);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SizedBox.expand(
      child: Column(
        crossAxisAlignment: .center,
        mainAxisAlignment: .center,
        children: [
          TextButton(
            onPressed: _randomAddition,
            child: Text('Random: ${_randomValue ?? ''}'),
          ),

          TextButton(
            onPressed: _increment,
            child: Text('Counter: ${_counter ?? ''}'),
          ),
        ],
      ),
    ),
  );
}
