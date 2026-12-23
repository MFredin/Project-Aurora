import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

/// A book in the free catalogue, not yet in the library.
class FreeBook {
  const FreeBook(this.number, this.title, this.author, this.language);

  /// Project Gutenberg's number for it.
  final int number;
  final String title;
  final String author;
  final String language;

  /// The id it has once in the library, so it is only added once.
  String get libraryId => 'pg-$number';
}

/// Words are matched without regard to case or accents.
String searchable(String text) {
  const accented = 'àáâãäåæçèéêëìíîïñòóôõöøùúûüýÿœ';
  const plain = 'aaaaaaaceeeeiiiinoooooouuuuyyo';
  return String.fromCharCodes([
    for (final unit in text.toLowerCase().codeUnits)
      accented.codeUnits.contains(unit)
          ? plain.codeUnitAt(accented.codeUnits.indexOf(unit))
          : unit,
  ]);
}

/// The catalogue, prepared once for searching.
class FreeBookCatalogue {
  FreeBookCatalogue(this.books)
      : _keys = [
          for (final b in books) searchable('${b.title} ${b.author}'),
        ];

  factory FreeBookCatalogue.parse(String json) => FreeBookCatalogue([
        for (final e in jsonDecode(json) as List)
          FreeBook(e[0] as int, e[1] as String, e[2] as String, e[3] as String),
      ]);

  final List<FreeBook> books;
  final List<String> _keys;

  /// Books with every word of [query] in the title or author. Titles that
  /// start with the query come first, then English, then older additions,
  /// which tend to be the better known works.
  List<FreeBook> search(String query, {int limit = 50}) {
    final wanted = searchable(query.trim());
    if (wanted.length < 2) return const [];
    final words = wanted.split(RegExp(r'\s+'));
    final found = [
      for (var i = 0; i < books.length; i++)
        if (words.every(_keys[i].contains)) i,
    ];
    int rank(int i) =>
        (_keys[i].startsWith(wanted) ? 0 : 2) +
        (books[i].language == 'en' ? 0 : 1);
    found.sort((a, b) {
      final by = rank(a).compareTo(rank(b));
      return by != 0 ? by : books[a].number.compareTo(books[b].number);
    });
    return [for (final i in found.take(limit)) books[i]];
  }
}

class FreeBooksService {
  final Dio _dio = Dio();

  static const _site = 'https://mfredin.github.io/Project-Aurora/';
  static const _function =
      'https://europe-west1-ravnory.cloudfunctions.net/freeBook';

  /// Downloading needs a signed-in cloud account.
  bool get canDownload =>
      Firebase.apps.isNotEmpty && FirebaseAuth.instance.currentUser != null;

  /// The list published alongside the app.
  Future<FreeBookCatalogue> catalogue() async {
    final response = await _dio.getUri<String>(
      (kIsWeb ? Uri.base : Uri.parse(_site))
          .resolve('free_books/index.json'),
      options: Options(responseType: ResponseType.plain),
    );
    return FreeBookCatalogue.parse(response.data!);
  }

  /// The EPUB file for one book.
  Future<Uint8List> download(FreeBook book) async {
    final token = await FirebaseAuth.instance.currentUser!.getIdToken();
    final response = await _dio.get<List<int>>(
      _function,
      queryParameters: {'id': book.number},
      options: Options(
        responseType: ResponseType.bytes,
        headers: {'Authorization': 'Bearer $token'},
        receiveTimeout: const Duration(minutes: 2),
      ),
    );
    return Uint8List.fromList(response.data!);
  }
}
