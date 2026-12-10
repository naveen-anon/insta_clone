/// Thrown when a username (case-insensitive) has already been claimed by
/// another account. Usernames are claimed through the `usernames/{name}`
/// collection so two people can never get the same handle.
class UsernameTakenException implements Exception {
  final String username;
  const UsernameTakenException(this.username);

  @override
  String toString() => 'Username @$username is already taken.';
}
