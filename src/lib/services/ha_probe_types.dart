/// Shared probe types, so the native fetcher and HaProbe itself can
/// share one result shape without a circular import.
class ProbeFetchResponse {
  const ProbeFetchResponse(this.statusCode, this.body);
  final int statusCode;
  final String body;
}

class ProbeFetchOutcome {
  const ProbeFetchOutcome.response(this.response) : certHost = null;
  const ProbeFetchOutcome.networkFailure()
      : response = null,
        certHost = null;
  const ProbeFetchOutcome.certFailure(this.certHost) : response = null;

  final ProbeFetchResponse? response;
  final String? certHost;
  bool get isCertFailure => certHost != null;
}
