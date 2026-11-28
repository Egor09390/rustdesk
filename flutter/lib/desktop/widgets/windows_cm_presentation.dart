enum WindowsCmPresentation { idle, compact, details, approval, sidePage }

WindowsCmPresentation windowsCmPresentation({
  required bool hasClients,
  bool hasAuthorizedClient = false,
  bool requiresAttention = false,
  bool sidePageOpen = false,
  bool detailsRequested = false,
}) {
  if (!hasClients) return WindowsCmPresentation.idle;
  if (sidePageOpen) return WindowsCmPresentation.sidePage;
  if (requiresAttention) return WindowsCmPresentation.approval;
  return hasAuthorizedClient && !detailsRequested
      ? WindowsCmPresentation.compact
      : WindowsCmPresentation.details;
}
