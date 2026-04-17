import 'package:weekday_finder/core/errors/failures.dart';

/// Maps typed [Failure] instances to user-friendly display strings.
String mapFailureToMessage(Failure failure) {
  switch (failure.runtimeType) {
    case const (ServerFailure):
      return 'Something went wrong on our end. Please try again.';
    case const (CacheFailure):
      return 'Could not load cached data. Please search again.';
    case const (NetworkFailure):
      return 'You appear to be offline. Check your connection and try again.';
    case const (UnknownFailure):
      return 'An unexpected error occurred. Please try again later.';
    default:
      return 'An error occurred.';
  }
}
