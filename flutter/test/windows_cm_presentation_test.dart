import 'package:flutter_hbb/desktop/widgets/windows_cm_presentation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('authorized incoming sessions start with a compact status', () {
    expect(
      windowsCmPresentation(hasClients: true, hasAuthorizedClient: true),
      WindowsCmPresentation.compact,
    );
    expect(
      windowsCmPresentation(
        hasClients: true,
        hasAuthorizedClient: true,
        detailsRequested: true,
      ),
      WindowsCmPresentation.details,
    );
  });

  test('pending approval and open chat each require the full manager', () {
    expect(
      windowsCmPresentation(
        hasClients: true,
        hasAuthorizedClient: true,
        requiresAttention: true,
      ),
      WindowsCmPresentation.approval,
    );
    expect(
      windowsCmPresentation(
        hasClients: true,
        hasAuthorizedClient: true,
        requiresAttention: true,
        sidePageOpen: true,
      ),
      WindowsCmPresentation.sidePage,
    );
    expect(
      windowsCmPresentation(hasClients: false, sidePageOpen: true),
      WindowsCmPresentation.idle,
    );
  });
}
