import 'package:http/http.dart' as http;

/// Creates the HTTP transport selected by the composition root.
// Клиент құруды бөлек функцияға шығару composition root пен тесттерде transport-ты басқаруға көмектеседі.
http.Client createHttpClient() => http.Client();
