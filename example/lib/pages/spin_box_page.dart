import 'package:material_ui/material_ui.dart';
import 'package:yaru/yaru.dart';

class SpinBoxPage extends StatefulWidget {
  const SpinBoxPage({super.key});

  @override
  State<SpinBoxPage> createState() => _SpinBoxPageState();
}

class _SpinBoxPageState extends State<SpinBoxPage> {
  double _partitionSize = 64;
  double _scale = 1;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(kYaruPagePadding),
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: SizedBox(
            width: 280,
            child: Column(
              children: [
                YaruSpinBox(
                  value: _partitionSize,
                  min: 16,
                  max: 512,
                  decoration: const InputDecoration(labelText: 'Size (GiB)'),
                  increaseSemanticLabel: 'Increase size',
                  decreaseSemanticLabel: 'Decrease size',
                  onChanged: (value) => setState(() => _partitionSize = value),
                ),
                const SizedBox(height: 12),
                YaruSpinBox(
                  value: _scale,
                  min: 0.5,
                  max: 2,
                  step: 0.1,
                  pageStep: 0.5,
                  decimals: 1,
                  decoration: const InputDecoration(labelText: 'Scale'),
                  onChanged: (value) => setState(() => _scale = value),
                ),
                const SizedBox(height: 12),
                const YaruSpinBox(
                  value: 42,
                  decoration: InputDecoration(labelText: 'Read-only value'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
