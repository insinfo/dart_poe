// Port of org.apache.poi.xssf.usermodel.helpers.XSSFPasswordHelper and SheetProtection
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import '../../common/crypto/sha512.dart';
import '../../common/xml/dom.dart';
import '../../poifs/crypt/crypto_functions.dart';

class SheetProtectionOptions {
  bool sheet;
  bool objects;
  bool scenarios;
  bool formatCells;
  bool formatColumns;
  bool formatRows;
  bool insertColumns;
  bool insertRows;
  bool insertHyperlinks;
  bool deleteColumns;
  bool deleteRows;
  bool selectLockedCells;
  bool sort;
  bool autoFilter;
  bool pivotTables;
  bool selectUnlockedCells;

  SheetProtectionOptions({
    this.sheet = true,
    this.objects = false,
    this.scenarios = false,
    this.formatCells = true,
    this.formatColumns = true,
    this.formatRows = true,
    this.insertColumns = true,
    this.insertRows = true,
    this.insertHyperlinks = true,
    this.deleteColumns = true,
    this.deleteRows = true,
    this.selectLockedCells = false,
    this.sort = true,
    this.autoFilter = true,
    this.pivotTables = true,
    this.selectUnlockedCells = false,
  });
}

class SheetProtection {
  bool isProtected;
  String? passwordHash; // legacy XOR hash hex string (e.g. "ABCD")
  String? algorithmName; // e.g. "SHA-512"
  String? hashValue; // base64
  String? saltValue; // base64
  int spinCount;

  final SheetProtectionOptions options;

  SheetProtection({
    this.isProtected = false,
    this.passwordHash,
    this.algorithmName,
    this.hashValue,
    this.saltValue,
    this.spinCount = 100000,
    SheetProtectionOptions? options,
  }) : options = options ?? SheetProtectionOptions();

  int? get passwordHashInt =>
      passwordHash != null ? int.tryParse(passwordHash!, radix: 16) : null;
  set passwordHashInt(int? val) =>
      passwordHash = val?.toRadixString(16).toUpperCase().padLeft(4, '0');

  // Forwarding accessors to options
  bool get sheet => options.sheet;
  set sheet(bool v) => options.sheet = v;
  bool get objects => options.objects;
  set objects(bool v) => options.objects = v;
  bool get scenarios => options.scenarios;
  set scenarios(bool v) => options.scenarios = v;
  bool get formatCells => options.formatCells;
  set formatCells(bool v) => options.formatCells = v;
  bool get formatColumns => options.formatColumns;
  set formatColumns(bool v) => options.formatColumns = v;
  bool get formatRows => options.formatRows;
  set formatRows(bool v) => options.formatRows = v;
  bool get insertColumns => options.insertColumns;
  set insertColumns(bool v) => options.insertColumns = v;
  bool get insertRows => options.insertRows;
  set insertRows(bool v) => options.insertRows = v;
  bool get insertHyperlinks => options.insertHyperlinks;
  set insertHyperlinks(bool v) => options.insertHyperlinks = v;
  bool get deleteColumns => options.deleteColumns;
  set deleteColumns(bool v) => options.deleteColumns = v;
  bool get deleteRows => options.deleteRows;
  set deleteRows(bool v) => options.deleteRows = v;
  bool get selectLockedCells => options.selectLockedCells;
  set selectLockedCells(bool v) => options.selectLockedCells = v;
  bool get sort => options.sort;
  set sort(bool v) => options.sort = v;
  bool get autoFilter => options.autoFilter;
  set autoFilter(bool v) => options.autoFilter = v;
  bool get pivotTables => options.pivotTables;
  set pivotTables(bool v) => options.pivotTables = v;
  bool get selectUnlockedCells => options.selectUnlockedCells;
  set selectUnlockedCells(bool v) => options.selectUnlockedCells = v;

  bool get isPasswordSet =>
      passwordHash != null || (hashValue != null && saltValue != null);

  void setPassword(String? password, {String? algorithm}) {
    if (password == null) {
      passwordHash = null;
      algorithmName = null;
      hashValue = null;
      saltValue = null;
      isProtected = false;
      return;
    }

    isProtected = true;
    if (algorithm == null || algorithm.toLowerCase() == 'xor') {
      final xor = createXorVerifier1(password);
      passwordHash = xor.toRadixString(16).toUpperCase().padLeft(4, '0');
      algorithmName = 'xor';
      hashValue = null;
      saltValue = null;
    } else if (algorithm.toUpperCase() == 'SHA-512') {
      algorithmName = 'SHA-512';
      final rng = Random.secure();
      final salt = Uint8List(16);
      for (var i = 0; i < 16; i++) {
        salt[i] = rng.nextInt(256);
      }
      saltValue = base64.encode(salt);
      spinCount = 100000;
      final hash = hashPassword(
        password,
        () => Sha512(),
        salt,
        spinCount,
        iteratorFirst: false,
      );
      hashValue = base64.encode(hash);
      passwordHash = null;
    } else {
      throw UnsupportedError('Unsupported protection hash algorithm: $algorithm');
    }
  }

  bool validatePassword(String password) {
    if (passwordHash != null) {
      final expected = int.tryParse(passwordHash!, radix: 16);
      final actual = createXorVerifier1(password);
      return expected == actual;
    }

    if (algorithmName == 'SHA-512' && hashValue != null && saltValue != null) {
      final salt = base64.decode(saltValue!);
      final actual = hashPassword(
        password,
        () => Sha512(),
        salt,
        spinCount,
        iteratorFirst: false,
      );
      return base64.encode(actual) == hashValue;
    }

    return false;
  }

  factory SheetProtection.fromXml(XmlElement el) {
    final opts = SheetProtectionOptions(
      sheet: el.getAttribute('sheet') == null || el.getAttribute('sheet') == '1',
      objects: el.getAttribute('objects') == '1',
      scenarios: el.getAttribute('scenarios') == '1',
      formatCells: el.getAttribute('formatCells') == null || el.getAttribute('formatCells') == '1',
      formatColumns: el.getAttribute('formatColumns') == null || el.getAttribute('formatColumns') == '1',
      formatRows: el.getAttribute('formatRows') == null || el.getAttribute('formatRows') == '1',
      insertColumns: el.getAttribute('insertColumns') == null || el.getAttribute('insertColumns') == '1',
      insertRows: el.getAttribute('insertRows') == null || el.getAttribute('insertRows') == '1',
      insertHyperlinks: el.getAttribute('insertHyperlinks') == null || el.getAttribute('insertHyperlinks') == '1',
      deleteColumns: el.getAttribute('deleteColumns') == null || el.getAttribute('deleteColumns') == '1',
      deleteRows: el.getAttribute('deleteRows') == null || el.getAttribute('deleteRows') == '1',
      selectLockedCells: el.getAttribute('selectLockedCells') == '1',
      sort: el.getAttribute('sort') == null || el.getAttribute('sort') == '1',
      autoFilter: el.getAttribute('autoFilter') == null || el.getAttribute('autoFilter') == '1',
      pivotTables: el.getAttribute('pivotTables') == null || el.getAttribute('pivotTables') == '1',
      selectUnlockedCells: el.getAttribute('selectUnlockedCells') == '1',
    );
    return SheetProtection(
      isProtected: true,
      passwordHash: el.getAttribute('password'),
      algorithmName: el.getAttribute('algorithmName'),
      hashValue: el.getAttribute('hashValue'),
      saltValue: el.getAttribute('saltValue'),
      spinCount: int.tryParse(el.getAttribute('spinCount') ?? '100000') ?? 100000,
      options: opts,
    );
  }

  XmlElement toXmlNode() {
    final attrs = <XmlAttribute>[
      XmlAttribute('sheet', sheet ? '1' : '0'),
      XmlAttribute('objects', objects ? '1' : '0'),
      XmlAttribute('scenarios', scenarios ? '1' : '0'),
      XmlAttribute('formatCells', formatCells ? '1' : '0'),
      XmlAttribute('formatColumns', formatColumns ? '1' : '0'),
      XmlAttribute('formatRows', formatRows ? '1' : '0'),
      XmlAttribute('insertColumns', insertColumns ? '1' : '0'),
      XmlAttribute('insertRows', insertRows ? '1' : '0'),
      XmlAttribute('insertHyperlinks', insertHyperlinks ? '1' : '0'),
      XmlAttribute('deleteColumns', deleteColumns ? '1' : '0'),
      XmlAttribute('deleteRows', deleteRows ? '1' : '0'),
      XmlAttribute('selectLockedCells', selectLockedCells ? '1' : '0'),
      XmlAttribute('sort', sort ? '1' : '0'),
      XmlAttribute('autoFilter', autoFilter ? '1' : '0'),
      XmlAttribute('pivotTables', pivotTables ? '1' : '0'),
      XmlAttribute('selectUnlockedCells', selectUnlockedCells ? '1' : '0'),
    ];

    if (passwordHash != null) {
      attrs.add(XmlAttribute('password', passwordHash!));
    } else if (algorithmName != null && hashValue != null && saltValue != null) {
      attrs.add(XmlAttribute('algorithmName', algorithmName!));
      attrs.add(XmlAttribute('hashValue', hashValue!));
      attrs.add(XmlAttribute('saltValue', saltValue!));
      attrs.add(XmlAttribute('spinCount', '$spinCount'));
    }

    return XmlElement('sheetProtection', attrs);
  }
}
