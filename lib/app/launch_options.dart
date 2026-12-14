final _profilePattern = RegExp(r'^[A-Za-z0-9_-]{1,20}$');

String? profileFromArguments(List<String> arguments) {
    for (final argument in arguments) {
        if (argument.startsWith('--profile=')) {
            return _validProfile(argument.substring('--profile='.length));
        }
    }
    return null;
}

String? profileFromUrl(Uri url) => _validProfile(url.queryParameters['profile']);

String? _validProfile(String? profile) {
    return profile != null && _profilePattern.hasMatch(profile) ? profile : null;
}
