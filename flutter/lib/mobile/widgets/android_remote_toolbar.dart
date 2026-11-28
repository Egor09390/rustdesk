import 'package:flutter/material.dart';

class AndroidRemoteToolbar extends StatelessWidget {
  const AndroidRemoteToolbar({
    super.key,
    required this.controls,
    required this.expanded,
    required this.toggle,
  });

  final List<Widget> controls;
  final bool expanded;
  final Widget toggle;

  @override
  Widget build(BuildContext context) {
    return BottomAppBar(
      color: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      padding: EdgeInsets.zero,
      child: SizedBox(
        height: 48,
        child: LayoutBuilder(builder: (context, constraints) {
          final buttonWidth = (constraints.maxWidth / (controls.length + 3))
              .clamp(0.0, 48.0)
              .toDouble();
          final edgeGap = controls.length > 2 ? buttonWidth / 8 : 0.0;
          final centerGap = buttonWidth / 6;
          final centerGaps = controls.length > 3 ? controls.length - 3 : 0;
          return Row(
            textDirection: TextDirection.ltr,
            children: [
              const Spacer(),
              SizedBox(
                width: controls.length * buttonWidth +
                    2 * edgeGap +
                    centerGaps * centerGap,
                child: expanded
                    ? Row(children: [
                        for (var i = 0; i < controls.length; i++) ...[
                          if (i > 0)
                            SizedBox(
                              width: i == 1 || i == controls.length - 1
                                  ? edgeGap
                                  : centerGap,
                            ),
                          SizedBox(width: buttonWidth, child: controls[i]),
                        ],
                      ])
                    : null,
              ),
              Expanded(
                child: Center(
                  child: SizedBox(width: buttonWidth, child: toggle),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}
