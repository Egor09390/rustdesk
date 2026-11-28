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
          return Row(
            textDirection: TextDirection.ltr,
            children: [
              const Spacer(),
              SizedBox(
                width: controls.length * buttonWidth,
                child: expanded
                    ? Row(children: [
                        for (final button in controls)
                          SizedBox(width: buttonWidth, child: button),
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
