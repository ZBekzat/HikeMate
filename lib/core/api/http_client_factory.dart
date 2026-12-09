import 'package:http/http.dart' as http;

/// Creates the HTTP transport selected by the composition root.
http.Client createHttpClient() => http.Client();
