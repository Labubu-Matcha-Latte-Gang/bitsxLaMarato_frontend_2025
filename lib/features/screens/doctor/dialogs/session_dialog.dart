import 'package:flutter/material.dart';

import '../../../../services/patient_repository.dart';

/// Holds a dialog about one patient: once [repository]'s session is no longer
/// [session] it shows nothing and closes itself.
class SessionDialog extends StatelessWidget {
  const SessionDialog({
    super.key,
    required this.repository,
    required this.session,
    required this.child,
  });

  final PatientRepository repository;
  final int session;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: repository,
        child: child,
        builder: (context, child) {
          if (repository.session == session) return child!;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!context.mounted) return;
            final route = ModalRoute.of(context);
            // Not pop: something else may lie on top.
            if (route != null && route.isActive) {
              Navigator.of(context).removeRoute(route);
            }
          });
          return const SizedBox.shrink();
        },
      );
}

/// Whether a page lies over [own], the page that asked for something: the
/// user has gone elsewhere. Dialogs do not count.
bool coveredByPage(NavigatorState navigator, [Route<Object?>? own]) {
  Route<Object?>? top;
  // Only looks: true on the first route pops nothing.
  navigator.popUntil((route) {
    top = route;
    return true;
  });
  return top is PageRoute && top != own;
}
