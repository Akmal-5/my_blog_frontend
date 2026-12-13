import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'api/api_client.dart';
import 'api/secure_token_store.dart';
import 'config.dart';
import 'screens/feed_screen.dart';
import 'session.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final api = ApiClient(baseUrl: apiUrl, tokenStore: SecureTokenStore());
  await api.restoreSession();
  runApp(MyBlogApp(session: Session(api)));
}

class MyBlogApp extends StatelessWidget {
  const MyBlogApp({super.key, required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      session: session,
      child: MaterialApp(
        title: 'my_blog',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const FeedScreen(),
      ),
    );
  }
}
