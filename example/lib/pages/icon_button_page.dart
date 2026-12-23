import 'package:material_ui/material_ui.dart';
import 'package:yaru/yaru.dart';

class IconButtonPage extends StatefulWidget {
  const IconButtonPage({super.key});

  @override
  State<IconButtonPage> createState() => _IconButtonPageState();
}

class _IconButtonPageState extends State<IconButtonPage> {
  static const _ubuntuLogoLabel = 'Ubuntu logo';

  bool _selected = false;
  @override
  Widget build(BuildContext context) {
    return YaruScrollViewUndershoot.builder(
      builder: (context, controller) {
        return ListView(
          controller: controller,
          padding: const EdgeInsets.all(kYaruPagePadding),
          children: [
            Row(
              children: [
                YaruIconButton(
                  onPressed: () {},
                  icon: const Icon(
                    YaruIcons.ubuntu_logo,
                    semanticLabel: _ubuntuLogoLabel,
                  ),
                  tooltip: _ubuntuLogoLabel,
                ),
                const SizedBox(width: 10),
                YaruIconButton(
                  onPressed: () => setState(() => _selected = !_selected),
                  isSelected: _selected,
                  icon: const Icon(YaruIcons.eye),
                  tooltip: 'View',
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
