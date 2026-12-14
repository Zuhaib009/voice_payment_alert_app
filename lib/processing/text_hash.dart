import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../parsing/transaction_parser.dart';

/// SHA-256 of the normalised, lower-cased text. Mirrors TextHash.kt.
String textHash(String text) => sha256
    .convert(utf8.encode(TransactionParser.normalize(text).toLowerCase()))
    .toString();
