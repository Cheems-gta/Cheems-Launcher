import 'package:flutter/material.dart';

import 'catalog.dart';
import 'install_components.dart';
import 'mod_loaders.dart';

class ComponentPicker extends StatelessWidget {
  final ComponentPlan plan;
  final bool disabled;
  final String revision;
  final ValueChanged<String> onRevision;
  final VoidCallback onChange;

  const ComponentPicker({super.key, required this.plan, required this.disabled,
    required this.revision, required this.onRevision, required this.onChange});

  Future<int?> pick(BuildContext context, String title, List<String> options, int current) {
    return showDialog<int>(context: context, builder: (dialog) => SimpleDialog(
      title: Text(title),
      children: [
        for (int i = 0; i < options.length; i++)
          ListTile(title: Text(options[i]), selected: current == i,
            trailing: current == i ? const Icon(Icons.check) : null,
            onTap: () => Navigator.pop(dialog, i)),
      ],
    ));
  }

  Future<void> revisions(BuildContext context) async {
    final versions = loaderVersions(plan.game, plan.loader);
    final index = await pick(context, '${modLoaders[plan.loader]} 加载器版本',
      ['${versions.first} · 默认', ...versions.skip(1)],
      revision.isEmpty ? 0 : versions.indexOf(revision));
    if (context.mounted && index != null) onRevision(index == 0 ? '' : versions[index]);
  }

  Future<void> mod(BuildContext context, String name) async {
    final choices = plan.options[name]!;
    final index = await pick(context, name, ['不添加', ...choices.map(componentVersion)],
        choices.indexWhere((item) => item == plan.selected[name]) + 1);
    if (!context.mounted || index == null) return;
    plan.choose(name, index == 0 ? null : choices[index-1]);
    onChange();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final versions = loaderVersions(plan.game,plan.loader);
    final files = plan.jars;
    Widget group(String title, List<Widget> items) => Wrap(
      spacing: 8, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center,
      children: [SizedBox(width: 78, child: Text(title,style: theme.textTheme.titleSmall)), ...items],
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.start,children: [
      group('加载器版本',[
        OutlinedButton.icon(
          onPressed: disabled ? null : () => revisions(context),
          icon: const Icon(Icons.expand_more, size: 18),
          label: Text(revision.isEmpty ? '${versions.first} · 默认' : revision),
        ),
        Text('共 ${versions.length} 个版本', style:theme.textTheme.bodySmall),
      ]),
      if (plan.mods.isNotEmpty)
        group('前置 Mod',[
          for (final name in plan.mods)
            FilterChip(
              visualDensity: VisualDensity.compact,
              selected: plan.selected.containsKey(name),
              label: Text(plan.selected[name] == null ? name :
                  '$name ${componentVersion(plan.selected[name]!)}'),
              onSelected: disabled ? null : (_) => mod(context,name),
            ),
        ]),
      group('光影', [
        if (plan.engineFiles.isEmpty)
          Text(plan.loader == 'forge' ? '暂无自动安装方案，可在本地 Mod 导入兼容的 OptiFine。' :
              '该组合暂无兼容的光影加载器。',style:theme.textTheme.bodySmall)
        else ...[
          ChoiceChip(visualDensity: VisualDensity.compact, label:const Text('不添加'),selected:!plan.engine,
            onSelected:disabled ? null : (_){plan.engine=false;plan.pack=null;onChange();}),
          ChoiceChip(visualDensity: VisualDensity.compact, label:Text('仅装 ${plan.engineName}'),selected:plan.engine && plan.pack==null,
            onSelected:disabled ? null : (_){plan.engine=true;plan.pack=null;onChange();}),
          for(final name in plan.packs)
            ChoiceChip(visualDensity: VisualDensity.compact, label:Text(name),selected:plan.pack==name,
              onSelected:disabled ? null : (_){plan.engine=true;plan.pack=name;onChange();}),
        ],
      ]),
      if (plan.engine)
        Text('将安装 ${plan.engineName} 和所需依赖。部分设备可能出现地形缺失或黑屏。',
            style:TextStyle(color:theme.colorScheme.error)),
      if (files.isNotEmpty)
        Text('本次添加 · ${[...files.map(componentFile), if (plan.pack != null) componentFile(plan.options[plan.pack]!.first)].join("、")}',
          style:theme.textTheme.bodySmall),
    ]);
  }
}
