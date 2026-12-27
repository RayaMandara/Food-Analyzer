import 'package:material_ui/material_ui.dart';

class CoachIntro extends StatelessWidget {
  const CoachIntro({
    super.key,
    required this.greeting,
    required this.note,
    required this.started,
  });
  final Widget greeting;
  final String note;
  final DateTime started;

  @override
  Widget build(BuildContext context) {
    final elapsed = DateTime.now().difference(started).inMilliseconds;
    final skip = MediaQuery.disableAnimationsOf(context) || elapsed >= 2200;
    return TweenAnimationBuilder<double>(
      tween: Tween(
        begin: skip ? 1.0 : (elapsed / 2200).clamp(0.0, 1.0),
        end: 1,
      ),
      duration: Duration(milliseconds: skip ? 0 : 2200 - elapsed),
      builder: (context, t, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          greeting,
          Padding(
            padding: const EdgeInsets.only(left: 40, bottom: 14),
            child: t > .6
                ? Opacity(
                    opacity: ((t - .6) / .4).clamp(0, 1),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        note,
                        style: const TextStyle(height: 1.45, fontSize: 15),
                      ),
                    ),
                  )
                : const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text('Coach sedang mengetik…'),
                  ),
          ),
        ],
      ),
    );
  }
}
