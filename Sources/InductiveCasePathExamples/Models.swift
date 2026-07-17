import CasePathAlgebra

// MARK: - HTTP Response Domain

/// A specific success payload. Having a nested @Prism enum lets us build a 2-hop
/// InductiveCasePath from HttpOutcome all the way down to a String payload.
@Prism
enum SuccessResult: Sendable {
    case data(String)
    case redirect(String)
    case noContent
}

/// An HTTP-level outcome covering all three case shapes:
/// single-value (.success, .clientError), multi-value (.serverError), void (.pending).
@Prism
enum HttpOutcome: Sendable {
    case success(SuccessResult)
    case clientError(Int)
    case serverError(Int, String)
    case pending
}
